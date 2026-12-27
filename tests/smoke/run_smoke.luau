-- Headless smoke run: executes Roblox-facing modules against RobloxMock.
-- Run from repo root: tools/luau-runner/target/release/luau-runner tests/smoke/run_smoke.luau
local Mock = require("tests/smoke/RobloxMock")
-- `require("src/shared")` path-proxy stands in for ReplicatedStorage.Shared
local sharedProxy = setmetatable({ __path = "src/shared" }, {
	__index = function(_, k)
		local function px(path)
			return setmetatable({ __path = path }, { __index = function(_, kk) return px(path .. "/" .. kk) end })
		end
		return px("src/shared/" .. k)
	end,
})
Mock.install(sharedProxy)

local passed, failed = 0, 0
local function check(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok   " .. name)
	else
		failed += 1
		print("FAIL " .. name .. "\n     " .. tostring(err))
	end
end

local Recipes = require("src/shared/Config/Recipes")
local CupBuilder = require("src/shared/CupBuilder")

check("CupBuilder builds every recipe (layered, shaken+sealed, held)", function()
	for _, r in Recipes.List do
		for _, variant in { { shaken = false, sealed = false }, { shaken = true, sealed = true } } do
			local snap = { cup = "cup_large", tea = r.tea, addins = r.addins, toppings = r.toppings, ice = "extra", shaken = variant.shaken, sealed = variant.sealed }
			local m = CupBuilder.build(snap, { recipeId = r.id })
			assert(m.PrimaryPart, "no primary part for " .. r.id)
			assert(#m:GetChildren() > 3, "too few parts for " .. r.id)
			CupBuilder.build(snap, { recipeId = r.id, anchored = false })
		end
	end
	CupBuilder.build({ cup = "cup_regular", addins = {}, toppings = {} }) -- empty cup
	CupBuilder.build({ cup = "cup_regular", addins = { "brown_sugar" }, toppings = { "cream_foam" } })
end)

local WorldService = require("src/server/Services/WorldService")
check("WorldService builds village + 8 shops + plaza buildings", function()
	local before = Mock.created
	WorldService.Init()
	local plots = WorldService.all()
	assert(#plots == 8, "expected 8 plots")
	-- Shops don't overlap: 64-stud spacing on two rows.
	for i = 1, #plots do
		for j = i + 1, #plots do
			local a, b = plots[i].origin.Position, plots[j].origin.Position
			assert((a - b).Magnitude >= 63.9, "plots " .. i .. "/" .. j .. " too close")
		end
	end
	-- Plaza buildings each open a real menu.
	local menus = {}
	for _, d in workspace:GetDescendants() do
		if d.Name == "PlazaPrompt" then
			menus[d.Parent:GetAttribute("Menu")] = true
		end
	end
	for _, m in { "market", "recipes", "themes", "upgrades" } do
		assert(menus[m], "plaza prompt for " .. m)
	end
	assert(WorldService.leaderboardRows, "leaderboard board")
	for _, p in plots do
		for _, st in { "Brewer", "Mixins", "Toppings", "IceSugar", "ShakeSeal", "Counter" } do
			assert(p.stations[st], "plot " .. p.id .. " missing station " .. st)
			assert(p.stations[st]:FindFirstChild("StationPrompt"), "no prompt on " .. st)
		end
		assert(#p.seatCFs == 4, "seats")
	end
	local spawns = {}
	for _, d in workspace:GetDescendants() do
		if d:IsA("SpawnLocation") then table.insert(spawns, d) end
	end
	assert(#spawns == 1 and spawns[1].Neutral, "exactly one neutral village spawn")
	assert((spawns[1].Position - Vector3.new(0, 0, 0)).Magnitude > 20, "spawn is away from the fountain")
	print(string.format("     world instances created: %d (parts: %d)", Mock.created - before, Mock.byClass.Part or 0))
end)

check("Themes recolor every shop and the tier-2 patio toggles with seats", function()
	local Themes = require("src/shared/Config/Themes")
	local p = WorldService.all()[1]
	for _, t in Themes.List do
		WorldService.applyCosmetics(p, { fairy_lights = true }, 2, t.id)
	end
	assert(p.cosmetics.tier2.Parent == p.model, "patio shown at tier 2")
	assert(#p.seatCFs == p.baseSeatCount + 4, "patio seats added")
	-- a wall now has the last theme's wall color
	local wall
	for _, d in p.model:GetDescendants() do
		if d:GetAttribute("ThemeRole") == "wall" then wall = d break end
	end
	local want = Color3.fromHex(Themes.List[#Themes.List].colors.wall)
	assert(math.abs(wall.Color.R - want.R) < 1e-6, "wall recolored")
	WorldService.applyCosmetics(p, {}, 1, "classic")
	assert(p.cosmetics.tier2.Parent == nil and #p.seatCFs == p.baseSeatCount, "back to tier 1")
end)

check("Signs face the people reading them (SurfaceGui face points at the viewer)", function()
	local normals = { Front = Vector3.new(0, 0, -1), Back = Vector3.new(0, 0, 1), Right = Vector3.new(1, 0, 0),
		Left = Vector3.new(-1, 0, 0), Top = Vector3.new(0, 1, 0), Bottom = Vector3.new(0, -1, 0) }
	local function faces(label, viewer, what)
		local gui = label.Parent
		while gui and gui.ClassName ~= "SurfaceGui" do gui = gui.Parent end
		local part = gui.Parent
		local cf = part.CFrame
		local n = (cf * normals[gui.Face.Name]) - cf.Position
		local toViewer = viewer - part.Position
		local dot = n.X * toViewer.X + n.Y * toViewer.Y + n.Z * toViewer.Z
		assert(dot > 0, what .. " text faces away from its viewer")
	end
	for _, p in WorldService.all() do
		faces(p.sign, p.customerSpawnCF.Position, "shop " .. p.id .. " sign")
		faces(p.menu, p.spawnCF.Position, "shop " .. p.id .. " menu board")
	end
end)

check("Plot claim/release, ownership and station distance checks", function()
	local Players = game:GetService("Players")
	local a = Instance.new("Player"); Mock.setInternal(a, "UserId", 11); Mock.setInternal(a, "DisplayName", "Ana")
	local b = Instance.new("Player"); Mock.setInternal(b, "UserId", 12); Mock.setInternal(b, "DisplayName", "Ben")
	local pa = WorldService.claim(a)
	local pb = WorldService.claim(b)
	assert(pa and pb and pa ~= pb, "distinct plots")
	assert(WorldService.claim(a) == pa, "claim is idempotent")
	assert(pa.model:GetAttribute("OwnerUserId") == 11)
	-- Put Ana's character at HER brewer, then at Ben's brewer.
	local char = Instance.new("Model"); local hrp = Instance.new("Part", char); hrp.Name = "HumanoidRootPart"
	a.Character = char
	hrp.CFrame = pa.stations.Brewer.CFrame
	assert(WorldService.nearStation(a, "Brewer", 13), "near own brewer")
	assert(not WorldService.nearStation(a, "Counter", 3), "far from counter")
	hrp.CFrame = pb.stations.Brewer.CFrame
	assert(not WorldService.nearStation(a, "Brewer", 13), "standing at someone else's brewer must not count")
	WorldService.release(a)
	assert(pa.model:GetAttribute("OwnerUserId") == 0 and WorldService.get(a) == nil)
	local _ = Players
end)

local CustomerService = require("src/server/Services/CustomerService")
check("Customer NPCs build for every personality with order bubbles", function()
	local Customers = require("src/shared/Config/Customers")
	local plot = WorldService.all()[3]
	for _, def in Customers do
		local npc = CustomerService._buildNpc(def, plot.customerSpawnCF)
		CustomerService._fillBubble(npc, { recipeId = "rainbow_pearl_tea", cup = "cup_large", ice = "less", sweet = "half" })
		assert(npc.bubble.Enabled, "bubble enabled")
		-- Playtest: the old card floated 6.6 studs up and hid behind the shop sign.
		assert(npc.bubble.AlwaysOnTop, "order card draws on top of shop geometry")
		assert(npc.bubble.StudsOffsetWorldSpace.Y <= 4, "order card sits just above the head")
		if def == Customers[1] then
			CustomerService._hearts(npc, 3)
			Mock.runFor(0.5)
			local h = 0
			for _, c in npc.model:GetChildren() do if c.Name == "Heart" then h += 1 end end
			assert(h == 3, "hearts float up from a happy customer, got " .. h)
			Mock.runFor(2)
			for _, c in npc.model:GetChildren() do assert(c.Name ~= "Heart", "hearts clean up") end
		end
		assert(npc.bubble.Card.DrinkName.Text == "Galaxy Fruit Tea (L)", "card names the drink: " .. npc.bubble.Card.DrinkName.Text)
	end
end)

check("Menu board: one chalkboard row per recipe with its lid colour and ingredient icons", function()
	local p = WorldService.all()[2]
	WorldService.setMenu(p, { "classic_milk_tea", "brown_sugar_boba", "strawberry_milk_tea" })
	local rows = 0
	for _, c in p.menuList:GetChildren() do if c.ClassName == "Frame" then rows += 1 end end
	assert(rows == 3, "3 rows, got " .. rows)
	assert(p.menu.Text == "☕ Menu ☕", "title")
	local all = {}
	for _, r in require("src/shared/Config/Recipes").List do table.insert(all, r.id) end
	WorldService.setMenu(p, all, "thai_milk_tea")
	local g = p.menuList:FindFirstChildOfClass("UIGridLayout")
	local cols = math.floor(1 / g.CellSize.X.Scale + 0.5)
	local cells = 0
	for _, c in p.menuList:GetChildren() do if c.ClassName ~= "UIGridLayout" then cells += 1 end end
	assert(cells == WorldService.MenuMaxCells, "board caps at " .. WorldService.MenuMaxCells .. " cells, got " .. cells)
	assert(p.menuList:FindFirstChild("More") and p.menuList.More.Text:find("more"), "overflow note points at the Recipe Book")
	local sp = p.menuList:FindFirstChild("thai_milk_tea")
	assert(sp and sp.LayoutOrder == 1, "daily special is listed first")
	local starred = false
	for _, c in sp:GetChildren() do if c.ClassName == "TextLabel" and c.Text:sub(1, #"⭐") == "⭐" then starred = true end end
	assert(starred, "daily special is starred")
	local h = math.ceil(cells / cols) * (g.CellSize.Y.Offset + g.CellPadding.Y.Offset)
	assert(h <= 240 - 60 - 24 + 4, "every recipe fits on the board (" .. h .. "px, " .. cols .. " columns)")
	assert(g.CellSize.Y.Offset >= 16, "rows stay readable")
	WorldService.setMenu(p, {})
end)

-- ---------------------------------------------------------------- client UI
local Store = require("src/client/Controllers/Store")
local function fakeState(drink, order, tutorial)
	return {
		coins = 135, xp = 70, level = 2, levelInto = 10, levelNeed = 120, reputation = 3,
		order = order, drink = drink,
		recipes = { classic_milk_tea = { learned = true, made = 3, best = 3 }, strawberry_cloud = { discovered = true, made = 0, best = 0 } },
		upgrades = { tip_jar = true }, shopTier = 1, theme = "classic", ownedCosmetics = { strawberry_cafe = true }, tutorial = tutorial or { done = false, step = 1 },
		settings = { music = 0.6, sfx = 0.8, reducedMotion = false }, stats = { served = 3 }, plotId = 1, memoryOnly = true,
	}
end
local order = { id = 1, recipeId = "classic_milk_tea", cup = "cup_regular", ice = "regular", sweet = "half", customer = "Grandma Lin" }
local empty = { addins = {}, toppings = {}, shaken = false, sealed = false }
Store.state = fakeState(empty, order)

local HUD, StationPanel, Menus, WorldInteraction
check("Client UI initialises (HUD, panel, menus, world interaction)", function()
	-- A real character for the local player (the guide trail and auto-close read it).
	local myChar = Instance.new("Model")
	local myHrp = Instance.new("Part", myChar)
	myHrp.Name = "HumanoidRootPart"
	Mock.setInternal(Mock.localPlayer, "Character", myChar)
	require("src/client/Controllers/AudioController").init()
	HUD = require("src/client/Controllers/HUD")
	StationPanel = require("src/client/Controllers/StationPanel")
	Menus = require("src/client/Controllers/Menus")
	WorldInteraction = require("src/client/Controllers/WorldInteraction")
	local root = HUD.init()
	StationPanel.init(root, HUD.toast)
	Menus.init(root, HUD.toast)
	WorldInteraction.init(root)
	HUD.addMenuButton("📖", "Recipes", "Cream", function() end)
	HUD.toast("hello", "Gold")
	HUD.setStationOpen(true)
end)

local drinks = {
	{ "no cup", empty },
	{ "cup only", { cup = "cup_regular", addins = {}, toppings = {} } },
	{ "brewing", { cup = "cup_regular", brewing = "black_tea", addins = {}, toppings = {} } },
	{ "tea+milk+wrong", { cup = "cup_regular", tea = "black_tea", addins = { "milk", "strawberry" }, toppings = { "tapioca" } } },
	{ "ready to shake", { cup = "cup_regular", tea = "black_tea", addins = { "milk" }, toppings = { "tapioca" }, ice = "regular", sweet = "half" } },
	{ "shaken", { cup = "cup_regular", tea = "black_tea", addins = { "milk" }, toppings = { "tapioca" }, ice = "regular", sweet = "half", shaken = true } },
	{ "sealed", { cup = "cup_regular", tea = "black_tea", addins = { "milk" }, toppings = { "tapioca" }, ice = "regular", sweet = "half", shaken = true, sealed = true } },
}
for _, station in { "Brewer", "Mixins", "Toppings", "IceSugar", "ShakeSeal" } do
	check("Station panel renders every drink state: " .. station, function()
		local part = Instance.new("Part")
		for _, d in drinks do
			Store.state = fakeState(d[2], order)
			StationPanel.open(station, part)
			StationPanel.render(true)
		end
		Store.state = fakeState(empty, nil) -- free experimentation, no order
		StationPanel.render(true)
		StationPanel.close()
	end)
end

check("Menus render: recipe book, upgrades, settings", function()
	for _, m in { "recipes", "upgrades", "themes", "journal", "settings" } do
		Menus.open(m)
		Menus.close()
	end
end)

check("Recipe book: tier sections, mastery/best time on known cards, special starred; version in Settings", function()
	local gui = Mock.localPlayer.PlayerGui
	local function find(name)
		for _, d in gui:GetDescendants() do
			if d.Name == name then return d end
		end
		return nil
	end
	local st = Store.state
	st.recipes.classic_milk_tea = { learned = true, made = 7, best = 3, perfect = 5, bestTime = 14.2 }
	st.special = "classic_milk_tea"
	st.collections = { starter = true }
	Menus.open("recipes")
	for _, t in require("src/shared/Config/Recipes").Tiers do
		assert(find("Section_" .. t.id), "section header for " .. t.id)
	end
	assert(find("Section_starter").Text:find("Starter Sipper"), "finished collection shows its title")
	local cardC = find("Recipe_classic_milk_tea")
	assert(cardC, "classic card")
	local texts = {}
	for _, d in cardC:GetDescendants() do if d.ClassName == "TextLabel" then texts[d.Name] = d.Text; texts[d.Text] = true end end
	assert(texts.Mastery == "🥉 7/15 to Silver", "mastery progress: " .. tostring(texts.Mastery))
	assert(texts.BestTime == "⏱ Best 14.2s", "best time: " .. tostring(texts.BestTime))
	assert(texts["⭐ Classic Milk Tea"], "special starred in the book")
	local n = 0
	for _, d in gui:GetDescendants() do if d.Name:sub(1, 7) == "Recipe_" then n += 1 end end
	assert(n == #require("src/shared/Config/Recipes").List, "one card per recipe, got " .. n)
	Menus.close()
	-- 0.7.2 menu choice: summary card + an On-menu toggle on known drinks
	st.menu = { off = { taro_milk_tea = true }, info = { size = 2, known = 3, focused = false }, min = 3 }
	Menus.open("recipes")
	local mc = find("MenuCard")
	assert(mc and mc.Title.Text:find("Your menu: 2 of 3", 1, true), "menu card")
	local tog = nil
	for _, d in find("Recipe_classic_milk_tea"):GetDescendants() do if d.Name == "MenuToggle" then tog = d end end
	assert(tog and tog.Text:find("On menu", 1, true), "classic is on the menu")
	local origShop = Store.shop
	local shopSent = {}
	Store.shop = function(k, id) table.insert(shopSent, { k, id }) return false, "min" end
	tog.Activated:Fire()
	assert(shopSent[1][1] == "menuOff" and shopSent[1][2] == "classic_milk_tea", "toggle asks the server")
	Store.shop = origShop
	local t1, sub1 = Menus.menuSummary({ info = { size = 4, known = 9, focused = true } })
	assert(t1:find("4 of 9", 1, true) and sub1:find("Focused", 1, true) and sub1:find("+20%", 1, true), sub1)
	local _, sub2 = Menus.menuSummary({ info = { size = 9, known = 9, focused = false } })
	assert(sub2:find("Big menu", 1, true), sub2)
	Menus.close()
	st.menu = nil
	Menus.open("settings")
	local v = find("VersionLabel")
	assert(v and v.Text:find(require("src/shared/Config/Version").Version, 1, true), "version label in Settings")
	Menus.close()
	st.special = nil
	st.collections = nil
end)

check("Settings shows Studio test tools only when the Dev remote exists; wipe needs two taps", function()
	local rs = game:GetService("ReplicatedStorage")
	local function devButtons()
		local found = {}
		for _, d in Mock.localPlayer.PlayerGui:GetDescendants() do
			if d.ClassName == "TextButton" and (d.Text == "+1,000 coins" or d.Text == "Wipe my save" or d.Text == "Tap again to wipe") then
				found[d.Text] = d
			end
		end
		return found
	end
	Menus.open("settings")
	assert(next(devButtons()) == nil, "no test tools without the remote (live game)")
	Menus.close()
	local folder = rs:FindFirstChild("BobaRemotes") or Instance.new("Folder")
	folder.Name = "BobaRemotes"
	folder.Parent = rs
	local dev = Instance.new("RemoteFunction")
	dev.Name = "Dev"
	local calls = {}
	rawset(dev, "InvokeServer", function(_, cmd) table.insert(calls, cmd) return true, "ok" end)
	dev.Parent = folder
	Menus.open("settings")
	local b = devButtons()
	assert(b["+1,000 coins"] and b["Wipe my save"], "test tool buttons shown in Studio")
	b["+1,000 coins"].Activated:Fire()
	b["Wipe my save"].Activated:Fire()
	assert(#calls == 1 and calls[1] == "coins", "first tap on wipe only arms it")
	assert(b["Wipe my save"].Text == "Tap again to wipe")
	b["Wipe my save"].Activated:Fire()
	assert(#calls == 2 and calls[2] == "reset")
	Menus.close()
	dev:Destroy()
end)

check("First minute: welcome banner, progressive reveal, coach chip, step strip, first-serve result", function()
	local root = HUD.root
	local Store = require("src/client/Controllers/Store")
	HUD.setStationOpen(false)
	for _, n in { "📖|Recipes", "🛠|Upgrades", "⚙|Settings" } do
		local icon, label = string.match(n, "(.+)|(.+)")
		if not root.MenuButtons:FindFirstChild(label) then HUD.addMenuButton(icon, label, "Cream", function() end) end
	end
	local fresh = fakeState(empty, nil)
	fresh.tutorial = { done = false, step = 0 }
	fresh.stats = { served = 0 }
	fresh.coins = 0
	fresh.level = 1
	fresh.upgrades = {}
	HUD._resetWelcome()
	Store._apply(fresh)
	Mock.runFor(0.5)
	local menu = root.MenuButtons
	assert(root.Welcome.Visible, "welcome banner shows for a brand-new player")
	assert(string.find(root.Welcome.Title.Text, "Tester's Boba", 1, true), "banner names the player's stand")
	assert(not root.Coach.Visible, "coach waits while the banner is up")
	assert(not menu.Recipes.Visible and not menu.Upgrades.Visible and menu.Settings.Visible, "only ⚙ before the first serve")
	assert(not root.OrderCard.Visible, "no empty 'waiting' card during the welcome")
	local pills = 0
	for _, c in root.Stats:GetChildren() do if c:IsA("GuiObject") and c.Visible then pills += 1 end end
	assert(pills == 1, "only the coin pill before the first serve (got " .. pills .. ")")
	Mock.runFor(3.5)
	assert(not root.Welcome.Visible, "banner fades on its own")
	assert(root.Coach.Visible and root.Coach.Row.Line.Text == "Your first customer is on the way!", "coach: " .. root.Coach.Row.Line.Text)
	assert(not root.Coach.Buttons.Visible, "no Skip button on screen (moved to Settings)")
	-- first order arrives
	fresh.tutorial.step = 1
	fresh.order = order
	Store._apply(fresh)
	Mock.runFor(0.2)
	assert(root.OrderCard.Visible, "order card shows once there is an order")
	local steps = root.OrderCard.Steps
	local n = 0
	for _, c in steps:GetChildren() do if c:IsA("TextLabel") then n += 1 end end
	assert(n == 8, "classic milk tea = 8 steps, got " .. n)
	local cell = steps:FindFirstChildOfClass("UIGridLayout").CellSize.Y.Offset
	assert(steps.Size.Y.Offset == cell, "all 8 steps on one row (playtest: the 8th wrapped alone)")
	assert(root.Coach.Row.Line.Text == "Grab a cup at the Tea Brewer!" and root.Coach.Row.Sub.Text == "Step 1 of 8", root.Coach.Row.Line.Text .. " / " .. root.Coach.Row.Sub.Text)
	-- Brewer: the wanted tea is first, gold and badged; others are dimmed during the tutorial
	fresh.drink = { cup = "cup_regular", addins = {}, toppings = {} }
	fresh.level = 3 -- unlock a few teas so there is something to dim (locked ones stay grey)
	Store.state = fresh
	StationPanel.open("Brewer", Instance.new("Part"))
	StationPanel.render(true)
	local wanted, dimmed = nil, 0
	for _, d in root.StationPanel:GetDescendants() do
		if d.ClassName == "TextButton" and string.find(d.Text, "Black", 1, true) then wanted = d end
		if d.ClassName == "TextButton" and d.BackgroundTransparency > 0.3 then dimmed += 1 end
	end
	assert(wanted and wanted:FindFirstChild("Badge") and wanted.Badge.Text == "Wants this!", "wanted tea is badged")
	assert(dimmed >= 1, "other teas are dimmed in the tutorial")
	StationPanel.close()
	HUD.setStationOpen(false)
	fresh.level = 1
	-- first serve: dimmed world, one button, coach hidden until it's closed
	Store._fx("served", { accepted = true, stars = 3, coins = 20, xp = 10, bonus = 25, notes = {}, recipeId = "classic_milk_tea" })
	Mock.runFor(0.2)
	assert(root.ResultDim.Visible, "first serve dims the world")
	local function count(name) local n = 0 for _, c in root:GetChildren() do if c.Name == name then n += 1 end end return n end
	assert(count("Confetti") >= 20, "confetti for the first drink")
	Mock.runFor(0.4)
	assert(count("FlyingCoin") >= 3, "coins fly to the pill")
	Mock.runFor(3)
	assert(count("Confetti") == 0 and count("FlyingCoin") == 0, "celebration cleans up after itself")
	local btn = nil
	for _, d in root:GetDescendants() do if d.Name == "NextButton" then btn = d end end
	assert(btn and btn.Text == "Next customer ➜", "result card has one 'Next customer' button")
	Mock.runFor(6)
	assert(root.ResultDim.Visible, "first result waits for the tap")
	fresh.tutorial.step = 2
	fresh.stats = { served = 1 }
	fresh.order = nil
	fresh.coins = 45
	Store._apply(fresh)
	Mock.runFor(0.2)
	assert(not root.Coach.Visible, "coach hidden behind the result")
	btn.Activated:Fire()
	Mock.runFor(0.2)
	assert(not root.ResultDim.Visible and root.Coach.Visible, "closing the result brings back the coach")
	assert(root.Coach.Buttons.Visible, "final step has a 'Got it!' button")
	assert(menu.Recipes.Visible and menu.Upgrades.Visible, "menu revealed after the first serve")
	local fill = menu.Upgrades.GoalBar.Fill
	assert(math.abs(fill.Size.X.Scale - 45 / 80) < 0.01, "goal bar = coins / cheapest upgrade (Tip Jar 80)")
	assert(not menu.Upgrades.Badge.Visible, "NEW! badge only when affordable")
	fresh.coins = 90
	Store._apply(fresh)
	Mock.runFor(0.2)
	assert(menu.Upgrades.Badge.Visible, "NEW! badge when the first upgrade is affordable")
end)

check("Daily special on the order ticket; streak/special/mastery bonus line; milestone toasts", function()
	local root = HUD.root
	local st = fakeState(empty, order)
	st.special = "classic_milk_tea"
	Store._apply(st)
	Mock.runFor(0.2)
	local nameLabel, wants = nil, nil
	for _, d in root:GetDescendants() do
		if d.Name == "RecipeName" then nameLabel = d end
		if d.Name == "Wants" then wants = d end
	end
	assert(nameLabel and nameLabel.Text == "⭐ Classic Milk Tea", "ticket stars the special: " .. tostring(nameLabel and nameLabel.Text))
	assert(wants and wants.Text:find("special"), "ticket says it's today's special")
	Store._fx("served", { accepted = true, stars = 3, coins = 40, xp = 30, notes = {}, recipeId = "classic_milk_tea",
		streak = 3, streakCoins = 2, special = true, specialCoins = 9, masteryCoins = 1, masteryUp = 1, masteryReward = 20,
		collection = "starter", collectionReward = 60, newBest = true, seconds = 12.5 })
	Mock.runFor(0.2)
	local bonus = nil
	for _, d in root:GetDescendants() do if d.Name == "Bonuses" then bonus = d end end
	assert(bonus and bonus.Text:find("Streak x3") and bonus.Text:find("Special") and bonus.Text:find("Mastery"), "bonus line: " .. tostring(bonus and bonus.Text))
	local seen = {}
	for _ = 1, 30 do
		Mock.runFor(0.5)
		for _, d in root:GetDescendants() do
			if d.ClassName == "TextLabel" then
				for _, key in { "Perfect streak", "Bronze mastery", "Collection complete", "personal best" } do
					if d.Text:find(key, 1, true) then seen[key] = true end
				end
			end
		end
	end
	for _, key in { "Perfect streak", "Bronze mastery", "Collection complete", "personal best" } do
		assert(seen[key], "toast shown: " .. key)
	end
	HUD.closeResult()
	Store._apply(fakeState(empty, order))
end)

check("Compact Brewer sheet (600x224, tiles in one row, HOLD beside the meter); other stations stay full size", function()
	local root = HUD.root
	local panel = root.StationPanel
	local function find(name) for _, d in panel:GetDescendants() do if d.Name == name then return d end end return nil end
	local st = fakeState({ cup = "cup_regular", addins = {}, toppings = {} }, order)
	st.level = 6
	Store.state = st
	StationPanel.open("Brewer", Instance.new("Part"))
	StationPanel.render(true)
	assert(panel.Size.X.Offset == 600 and panel.Size.Y.Offset == 224, "brewer is the compact sheet")
	local row = find("TileRow")
	assert(row and row.ScrollingDirection.Name == "X", "teas in one horizontal row")
	local tiles = 0
	for _, c in row:GetChildren() do if c.ClassName == "TextButton" then tiles += 1; assert(c.Size.X.Offset == 92, "square tiles") end end
	assert(tiles == 6, "all six teas, got " .. tiles)
	-- steep step
	st.drink = { cup = "cup_regular", brewing = "black_tea", addins = {}, toppings = {} }
	StationPanel.render(true)
	local steepRow = find("SteepRow")
	assert(steepRow and steepRow:FindFirstChild("HoldButton") and steepRow:FindFirstChild("SteepBar"), "HOLD sits beside the meter")
	assert(steepRow.HoldButton.Size.Y.Offset >= 56, "big thumb target")
	StationPanel.close()
	Store.state = fakeState(empty, order)
	StationPanel.open("Mixins", Instance.new("Part"))
	StationPanel.render(true)
	assert(panel.Size.X.Offset == 700 and panel.Size.Y.Offset == 340, "mixins keeps the full panel")
	StationPanel.close()
	HUD.setStationOpen(false)
end)

check("Next marker + ring sit on the station's real top/base (kettles are rotated cylinders)", function()
	local GuideTrail = require("src/client/Controllers/GuideTrail")
	for _, p in WorldService.all() do
		local kettle = p.stations.Brewer
		-- vcyl: height along the part's X axis, turned upright. Size.Y is the diameter.
		local top = kettle.Position.Y + kettle.Size.X / 2
		local he = GuideTrail._halfExtents(kettle)
		assert(math.abs(he.Y - kettle.Size.X / 2) < 1e-3, "world height of an upright cylinder")
		GuideTrail.setTarget(kettle, false)
		local a = GuideTrail.anchor()
		assert(math.abs(a.Position.X - kettle.Position.X) < 1e-3 and math.abs(a.Position.Z - kettle.Position.Z) < 1e-3,
			"marker anchor is straight above the kettle (shop " .. p.id .. ")")
		assert(a.Position.Y > top and a.Position.Y < top + 1, "anchor just above the kettle top")
		GuideTrail.step(0.1)
		local ring = workspace.BobaGuide.NextRing
		assert(math.abs(ring.Position.Y - (kettle.Position.Y - kettle.Size.X / 2 + 0.06)) < 1e-3, "ring at the kettle base")
	end
	GuideTrail.setTarget(nil, false)
	-- the marker BillboardGui hangs on that anchor
	local marker = Mock.localPlayer.PlayerGui:FindFirstChild("NextMarker")
	assert(marker and marker.StudsOffsetWorldSpace.Y < 4, "marker offset is small and upright")
end)

check("Guide trail: dots run from the player to the next station on the shop floor; ring around the station", function()
	local GuideTrail = require("src/client/Controllers/GuideTrail")
	local plot = WorldService.all()[5]
	local brewer = plot.stations.Brewer
	local floorTop = GuideTrail._floorY(brewer)
	local floor = plot.model:FindFirstChild("Floor")
	assert(math.abs(floorTop - (floor.Position.Y + floor.Size.Y / 2)) < 1e-3, "trail sits on the shop floor")
	local hrp = Mock.localPlayer.Character.HumanoidRootPart
	hrp.CFrame = CFrame.new(brewer.Position + Vector3.new(0, 0, 24))
	GuideTrail.setTarget(brewer, true)
	local n = GuideTrail.step(0.1)
	assert(n >= 5, "a trail of dots, got " .. n)
	local folder = workspace:FindFirstChild("BobaGuide")
	local lastDist = math.huge
	for i = 1, n do
		local d = folder:FindFirstChild("TrailDot" .. i)
		assert(d.Transparency < 1, "dot visible")
		assert(not d.CanCollide and not d.CanQuery, "decor never blocks")
		local dist = (Vector3.new(d.Position.X, 0, d.Position.Z) - Vector3.new(brewer.Position.X, 0, brewer.Position.Z)).Magnitude
		assert(dist < lastDist, "dots lead toward the station")
		assert(dist >= 3.4, "trail stops short of the station")
		lastDist = dist
	end
	local ring = folder:FindFirstChild("NextRing")
	assert(ring.Transparency < 1, "ring shows")
	-- close to the station: trail hides, ring stays
	hrp.CFrame = CFrame.new(brewer.Position + Vector3.new(0, 0, 5))
	assert(GuideTrail.step(0.1) == 0, "no trail when you're already there")
	-- after the first drink: ring only
	hrp.CFrame = CFrame.new(brewer.Position + Vector3.new(0, 0, 24))
	GuideTrail.setTarget(brewer, false)
	assert(GuideTrail.step(0.1) == 0 and ring.Transparency < 1, "ring without trail after the first drink")
	GuideTrail.setTarget(nil, false)
	GuideTrail.step(0.1)
	assert(ring.Transparency == 1, "nothing when there is no next station")
end)

check("0.6 drink feel: fruit chunks, served cup on the result card, ambience slider, ingredient sounds", function()
	-- fruit pieces inside a strawberry drink, none in a plain milk tea
	local function kinds(snapshot)
		local m = CupBuilder.build(snapshot)
		local n = 0
		for _, d in m:GetDescendants() do if d:GetAttribute("Kind") == "fruit" then n += 1 end end
		m:Destroy()
		return n
	end
	assert(kinds({ cup = "cup_regular", tea = "green_tea", addins = { "strawberry" }, toppings = {} }) == 5, "5 strawberry chunks")
	assert(kinds({ cup = "cup_regular", tea = "black_tea", addins = { "milk" }, toppings = {} }) == 0, "no chunks without fruit")
	-- audio groups + ambience beds exist; ingredient styles map to their own sounds
	local SoundService = game:GetService("SoundService")
	for _, g in { "BobaMusic", "BobaSfx", "BobaAmbience" } do assert(SoundService:FindFirstChild(g), g .. " group") end
	local Audio = require("src/shared/Config/Audio")
	for key in Audio.Ambience do assert(SoundService:FindFirstChild("Ambience_" .. key), "ambience bed " .. key) end
	for style, name in Audio.StyleSfx do assert(Audio.Sfx[name], "StyleSfx." .. style .. " -> missing sfx " .. name) end
	require("src/client/Controllers/AudioController").ingredient({ style = "milk" })
	-- settings has three volume rows
	Menus.open("settings")
	local amb = false
	for _, d in HUD.root:GetDescendants() do
		if d.ClassName == "TextLabel" and string.find(d.Text, "Ambience", 1, true) then amb = true end
	end
	Menus.close()
	assert(amb, "ambience volume row in Settings")
end)

check("Atmosphere: rain particles, ambience beds, music mood, door chime on a new customer", function()
	local Atmosphere = require("src/client/Controllers/Atmosphere")
	local AudioController = require("src/client/Controllers/AudioController")
	local b = Atmosphere.beds(0, false, false)
	assert(b.birds_wind and not b.rain_window and not b.cafe_murmur, "sunny day: birds")
	b = Atmosphere.beds(1, false, true)
	assert(b.rain_window and b.cafe_murmur and not b.birds_wind, "rain + customer")
	assert(Atmosphere.beds(0, true, false).birds_wind == nil, "no birds at night")
	assert(Atmosphere.mood(1, false) == "rain" and Atmosphere.mood(0, true) == "night" and Atmosphere.mood(0, false) == nil)
	Atmosphere.init()
	local rain = workspace:FindFirstChild("BobaRain")
	assert(rain and rain.Drops.Enabled == false, "no rain particles in dry weather")
	workspace:SetAttribute("Rain", 1)
	Atmosphere.refresh()
	assert(rain.Drops.Enabled and rain.Drops.Rate > 0 and AudioController.mood == "rain")
	workspace:SetAttribute("Rain", 0)
	Atmosphere.refresh()
	assert(not rain.Drops.Enabled and AudioController.mood == nil)
	-- door chime when a new order id arrives (not on the first state)
	local played = {}
	local orig = AudioController.play
	AudioController.play = function(name) table.insert(played, name) end
	local st = fakeState(empty, nil)
	Store._apply(st)
	Mock.runFor(0.1)
	st = fakeState(empty, { id = 77, recipeId = "classic_milk_tea", cup = "cup_regular", ice = "regular", sweet = "half", customer = "Mo" })
	Store._apply(st)
	Mock.runFor(0.1)
	AudioController.play = orig
	assert(table.find(played, "door_chime"), "door chime for the new customer")
end)

check("Decorate: tabs, furniture grid by category, place flow with green/red ghost, finishes, café name box", function()
	local root = HUD.root
	local DecorMode = require("src/client/Controllers/DecorMode")
	-- a plot model with an origin so the ghost can be placed
	local world = workspace:FindFirstChild("BobaWorld") or Instance.new("Folder", workspace)
	world.Name = "BobaWorld"
	local plots = world:FindFirstChild("Plots") or Instance.new("Folder", world)
	plots.Name = "Plots"
	local plot = Instance.new("Model", plots)
	plot.Name = "Plot1"
	plot:SetAttribute("Origin", CFrame.new(0, 0, -74))
	local st = fakeState(empty, nil)
	st.level = 3
	st.coins = 200
	st.furniture = { owned = { potted_fern = 1, chair_oak = 1 }, placed = {} }
	st.finish = { floor = "theme", wall = "sage", accent = "theme", roof = "theme", apron = "none" }
	st.cozy = require("src/shared/Logic/Cozy").compute(require("src/shared/Config/Cozy"), require("src/shared/Config/Furniture"), { { id = "potted_fern" } }, st.finish, nil, "classic")
	Store._apply(st)
	Mock.runFor(0.1)
	Menus.open("themes")
	local menu = root.Menu
	local function find(name)
		for _, d in menu:GetDescendants() do if d.Name == name then return d end end
		return nil
	end
	assert(find("DecorTabs") and find("Tab_furniture") and find("Tab_name"), "four decorate tabs")
	assert(find("table_round_oak") and find("picnic_table"), "tables category lists tables")
	-- 0.7.1 Cozy card: rating, perks and a next-step hint
	local cozyCard = find("CozyCard")
	assert(cozyCard and cozyCard.Title.Text:find("Cozy rating", 1, true), "cozy card")
	assert(cozyCard.Hint.Text:find("Next", 1, true), "cozy hint: " .. cozyCard.Hint.Text)
	local t, perks, hint = Menus.cozyLines({ score = 47, level = 3, name = "Charming", icon = "🌷", tip = 3, patience = 4.5, nextAt = 70,
		hint = { kind = "set", id = "sakura", points = 8, need = 1 } })
	assert(t:find("Charming ★★★☆☆", 1, true) and perks:find("+3 🪙", 1, true) and perks:find("+4.5s", 1, true) and hint:find("1 more Sakura", 1, true), t .. perks .. hint)
	for _, h in { { kind = "finish", id = "accent", points = 2 }, { kind = "theme", points = 3 }, { kind = "more", points = 0 }, { kind = "category", id = "plants", points = 6 } } do
		local _, _, line = Menus.cozyLines({ score = 0, level = 0, name = "Plain", icon = "🪵", tip = 0, patience = 0, nextAt = 10, hint = h })
		assert(line:find("💡", 1, true) and not line:find("nil"), line)
	end
	local HUDc = require("src/client/Controllers/HUD")
	assert(HUDc.goalFor({ shopTier = 1, level = 3, upgrades = {} }).id == "expand", "expansion becomes the goal once unlocked")
	assert(HUDc.goalFor({ shopTier = 1, level = 1, upgrades = {} }).id == "tip_jar", "cheapest upgrade before that")
	assert(HUDc.goalFor({ shopTier = 3, level = 9, upgrades = {} }).id ~= "expand", "fully expanded: back to upgrades")
	assert(HUDc.cozyMessage({ up = true, icon = "☕", name = "Cozy", tip = 1, patience = 1.5 }):find("tip +1", 1, true))
	assert(find("potted_fern") == nil, "other categories hidden")
	-- switch category to plants: the starter fern has a Place button
	for _, d in menu:GetDescendants() do
		if d.ClassName == "TextButton" and string.find(d.Text, "Plants", 1, true) then d.Activated:Fire() end
	end
	Mock.runFor(0.1)
	local fern = find("potted_fern")
	local function deep(inst, name) for _, d in inst:GetDescendants() do if d.Name == name then return d end end return nil end
	assert(fern and deep(fern, "Place"), "starter fern can be placed")
	assert(find("giant_boba") == nil, "statue is decor, not a plant")
	-- place flow
	local sent = {}
	local origDecor = Store.decor
	Store.decor = function(...) table.insert(sent, { ... }) return true end
	deep(fern, "Place").Activated:Fire()
	Mock.runFor(0.1)
	assert(DecorMode.active and DecorMode.holding == "potted_fern", "placement mode with the fern")
	assert(not menu.Visible, "menu closes while placing")
	assert(root.DecorBar.Visible, "decor bar shows")
	local ghost = workspace:FindFirstChild("DecorGhost")
	assert(ghost and DecorMode.valid, "ghost starts on a legal spot")
	assert(ghost:FindFirstChildOfClass("Highlight"), "ghost is highlighted")
	DecorMode.setPointer(0.4, 27.2) -- on the queue line
	assert(not DecorMode.valid and DecorMode.reason == "path", "red on the customer path")
	assert(root.DecorBar.Hint.Text == DecorMode.Errors.path)
	assert(DecorMode.confirm() == false and #sent == 0, "invalid spot never reaches the server")
	DecorMode.setPointer(15.3, 26.6)
	assert(DecorMode.valid and DecorMode.x == 15 and DecorMode.z == 27, "snapped onto the grid, green")
	DecorMode.rotate()
	assert(DecorMode.r == 1)
	assert(DecorMode.confirm() and sent[1][1] == "place" and sent[1][2] == "potted_fern" and sent[1][3] == 15 and sent[1][4] == 27 and sent[1][5] == 1, "place sent snapped")
	assert(workspace:FindFirstChild("DecorGhost") == nil, "ghost cleared after placing")
	-- pick up a placed piece to move / store it
	st.furniture.placed = { { id = "potted_fern", x = 15, z = 27, r = 1 } }
	Store._apply(st)
	Mock.runFor(0.1)
	DecorMode.pickUp(1)
	assert(DecorMode.moving == 1 and root.DecorBar.Buttons.Store.Visible, "store button for a picked-up piece")
	assert(DecorMode.valid, "its own spot is fine while moving")
	assert(DecorMode.store() and sent[2][1] == "store" and sent[2][2] == 1)
	DecorMode.stop()
	assert(not root.DecorBar.Visible and menu.Visible, "Done returns to the Decorate menu")
	-- finishes tab and name tab
	Menus.decorTab("finishes")
	assert(find("floor") and find("wall") and find("apron") and find("pink_tile") and find("sage"), "finish swatches")
	assert(find("accent") and find("roof") and find("berry") and find("rose"), "outside paint swatches (0.7.1)")
	find("pink_tile").Activated:Fire()
	assert(sent[3][1] == "finish" and sent[3][2] == "floor" and sent[3][3] == "pink_tile")
	-- 0.7.2 cups tab: every design listed, buy / use buttons, gifts explained
	st.cups = { owned = { plain = true, kraft = true }, equipped = "plain" }
	Store._apply(st)
	Menus.decorTab("cups")
	for _, d in require("src/shared/Config/Cups").Designs do
		assert(find("Cup_" .. d.id), "cup card " .. d.id)
	end
	local function deepIn(inst, name) for _, d in inst:GetDescendants() do if d.Name == name then return d end end return nil end
	assert(deepIn(find("Cup_kraft"), "Use"), "owned cup can be used")
	assert(deepIn(find("Cup_strawberry_dots"), "Buy"), "unlocked cup can be bought")
	assert(deepIn(find("Cup_taro_stars"), "Buy") == nil and deepIn(find("Cup_taro_stars"), "Status").Text:find("Lv 4", 1, true), "level lock")
	assert(deepIn(find("Cup_royal_gold"), "Status").Text:find("Best Friends with Duchess Dot", 1, true), "gift explained")
	assert(deepIn(find("Cup_kraft"), "Sleeve"), "swatch draws the sleeve")
	deepIn(find("Cup_kraft"), "Use").Activated:Fire()
	assert(sent[#sent][1] == "cup" and sent[#sent][2] == "kraft", "use asks the server")
	deepIn(find("Cup_strawberry_dots"), "Buy").Activated:Fire()
	assert(sent[#sent][1] == "cupbuy" and sent[#sent][2] == "strawberry_dots")
	local CupPreview = require("src/client/Controllers/CupPreview")
	st.cups.equipped = "kraft"
	Store._apply(st)
	assert(CupPreview.design and CupPreview.design.id == "kraft", "previews wear the equipped cup")
	st.cups = nil
	Store._apply(st)
	Menus.decorTab("name")
	local box = find("NameBox")
	assert(box and box.ClassName == "TextBox", "name box")
	find("Idea").Activated:Fire()
	assert(#box.Text >= 3, "idea fills the box")
	find("SaveName").Activated:Fire()
	assert(sent[#sent][1] == "name" and sent[#sent][2] == box.Text)
	Store.decor = origDecor
	Menus.decorTab("furniture")
	Menus.close()
end)

check("Recipe Lab: button on the shaker bench (not in the tutorial), every result has a message", function()
	local st = fakeState({ cup = "cup_regular", tea = "black_tea", addins = { "milk" }, toppings = {} }, nil)
	st.tutorial = { done = true, step = 3 }
	st.stats = { served = 5 }
	Store._apply(st)
	Mock.runFor(0.1)
	local part = Instance.new("Part")
	StationPanel.open("ShakeSeal", part)
	StationPanel.render(true)
	local lab
	for _, d in HUD.root.StationPanel:GetDescendants() do if d.Name == "LabButton" then lab = d end end
	assert(lab, "lab button on the shaker panel")
	StationPanel.close()
	st.tutorial = { done = false, step = 1 }
	st.stats = { served = 0 }
	Store._apply(st)
	Mock.runFor(0.1)
	StationPanel.open("ShakeSeal", part)
	StationPanel.render(true)
	lab = nil
	for _, d in HUD.root.StationPanel:GetDescendants() do if d.Name == "LabButton" then lab = d end end
	assert(lab == nil, "no lab button during the tutorial")
	StationPanel.close()
	for _, p in {
		{ kind = "known", recipeId = "classic_milk_tea" }, { kind = "learnable", recipeId = "taro_milk_tea" },
		{ kind = "too_early", level = 6 }, { kind = "too_early", recipeId = "taro_milk_tea", level = 3 },
		{ kind = "close", matched = 2, total = 3, nudge = "Try a different topping.", hint = "Something cloudy." },
		{ kind = "nothing" }, { kind = "empty" },
	} do
		local msg = HUD.labMessage(p)
		assert(type(msg) == "string" and #msg > 10, "message for " .. p.kind)
	end
	assert(HUD.labMessage({ kind = "secret", recipeId = "strawberry_cloud" }) == nil, "secret is announced by the discovery toast")
	assert(not string.find(HUD.labMessage({ kind = "too_early", level = 6 }), "Golden", 1, true), "hidden recipe stays unnamed")
	Store._fx("lab", { kind = "nothing" })
	Store._fx("discovered", { recipeId = "strawberry_cloud", coins = 60 })
	Mock.runFor(0.2)
end)

check("Staff: hire cards show tier lock, level lock, hire button and on-shift; staff toasts", function()
	local gui = Mock.localPlayer.PlayerGui
	local function card(id)
		for _, d in gui:GetDescendants() do if d.Name == "Staff_" .. id then return d end end
		return nil
	end
	local function has(c, name)
		for _, d in c:GetDescendants() do if d.Name == name then return d end end
		return nil
	end
	local function texts(c)
		local t = {}
		for _, d in c:GetDescendants() do if d.ClassName == "TextLabel" or d.ClassName == "TextButton" then table.insert(t, d.Text) end end
		return table.concat(t, " | ")
	end
	local st = fakeState({ addins = {}, toppings = {}, sealed = false }, nil, { done = true, step = 3 })
	st.level, st.coins, st.shopTier, st.employees = 4, 300, 1, {}
	Store._apply(st)
	Menus.open("upgrades")
	assert(card("cashier") and card("server") and card("junior_barista"), "three staff cards")
	assert(texts(card("cashier")):find("Needs the Neighborhood Boba Shop", 1, true), "tier lock: " .. texts(card("cashier")))
	Menus.close()
	st.shopTier = 2
	st.level = 3
	Store._apply(st)
	Menus.open("upgrades")
	assert(has(card("cashier"), "Hire"), "cashier hire button at tier 2")
	assert(texts(card("server")):find("Reach Lv 4", 1, true), "server level lock")
	assert(texts(card("junior_barista")):find("Boba Café", 1, true), "junior barista needs tier 3")
	Menus.close()
	st.employees = { cashier = true }
	Store._apply(st)
	Menus.open("upgrades")
	assert(has(card("cashier"), "Hired"), "on shift")
	Menus.close()
	local msg = HUD.staffMessage({ kind = "helped", name = "Bao", recipeId = "classic_milk_tea", coins = 5 })
	assert(msg and msg:find("Bao made a Classic Milk Tea", 1, true), tostring(msg))
	assert(HUD.staffMessage({ kind = "seatTip", name = "Theo", coins = 2 }), "first seat tip toasts")
	assert(HUD.staffMessage({ kind = "seatTip", name = "Theo", coins = 2 }) == nil, "seat tips are throttled")
	Store._fx("staff", { kind = "helped", name = "Bao", recipeId = "classic_milk_tea", coins = 5 })
	Mock.runFor(0.2)
end)

check("Journal: every guest has a card; unmet are silhouettes; regular frame, hearts, next reward; tips and toasts", function()
	local gui = Mock.localPlayer.PlayerGui
	local function find(root, name)
		for _, d in root:GetDescendants() do if d.Name == name then return d end end
		return nil
	end
	local function texts(c)
		local t = {}
		for _, d in c:GetDescendants() do if d.ClassName == "TextLabel" or d.ClassName == "TextButton" then table.insert(t, d.Text) end end
		return table.concat(t, " | ")
	end
	local st = fakeState({ addins = {}, toppings = {}, sealed = false }, nil, { done = true, step = 3 })
	st.journal = { grandma = { met = 9, served = 8, level = 3 }, neighbor = { met = 1, served = 0, level = 1 } }
	st.hints = { strawberry_cloud = true, golden_mango = true }
	st.titles, st.photos = {}, {}
	Store._apply(st)
	Menus.open("journal")
	local Customers = require("src/shared/Config/Customers")
	for _, c in Customers do
		assert(find(gui, "Guest_" .. c.id), "journal card for " .. c.id)
	end
	local g = find(gui, "Guest_grandma")
	assert(texts(g):find("Grandma", 1, true) and texts(g):find("Regular", 1, true), texts(g))
	assert(texts(g):find("Served 8", 1, true), "counts: " .. texts(g))
	assert(texts(g):find("Best friends", 1, true), "next reward: " .. texts(g))
	local unmet = find(gui, "Guest_duchess_dot")
	assert(texts(unmet):find("rare visitor", 1, true), "VIP silhouette: " .. texts(unmet))
	assert(not texts(unmet):find("Duchess", 1, true), "unmet VIP name hidden")
	Menus.close()
	-- A Regular's tip shows the exact recipe for an undiscovered secret.
	Menus.open("recipes")
	local tip = find(find(gui, "Recipe_golden_mango"), "RegularTip")
	assert(tip and tip.Text:find("Oolong", 1, true), "regular tip lists the recipe")
	assert(find(find(gui, "Recipe_midnight_taro"), "RegularTip") == nil, "no tip without the gift")
	Menus.close()
	local m1 = HUD.journalMessage({ level = 1, name = "Coach Riley" })
	assert(m1 and m1:find("Coach Riley", 1, true), tostring(m1))
	local m3 = HUD.journalMessage({ level = 3, levelName = "Regular", name = "Grandma Lin", furniture = "paper_lantern", coins = 0 })
	assert(m3:find("Regular", 1, true) and m3:find("Lantern", 1, true), m3)
	Store._fx("journal", { level = 2, levelName = "Friendly", name = "Sam", coins = 30 })
	Mock.runFor(3)
end)

check("Rush hour: banner in the coach slot with a countdown, start/end toasts, music mood", function()
	local gui = Mock.localPlayer.PlayerGui
	local function find(name)
		for _, d in gui:GetDescendants() do if d.Name == name then return d end end
		return nil
	end
	local line, sub = HUD.eventLine({ name = "Rush Hour", icon = "⚡", left = 102, coinBonus = 0.2, served = 3 }, 0)
	assert(line == "⚡ Rush Hour! 1:42 left", line)
	assert(sub:find("+20% coins", 1, true) and sub:find("3 served", 1, true), sub)
	local realClock = os.clock
	os.clock = Mock.clock -- the countdown reads os.clock; make it follow the mock scheduler
	local st = fakeState({ addins = {}, toppings = {}, sealed = false }, nil, { done = true, step = 3 })
	st.event = { id = "rush_hour", name = "Rush Hour", icon = "⚡", color = "Gold", left = 90, coinBonus = 0.25, served = 0, bonus = 0 }
	Store._apply(st)
	local coach = find("Coach")
	assert(coach.Visible, "banner visible")
	assert(find("Line").Text:find("Rush Hour", 1, true), "banner text: " .. find("Line").Text)
	Mock.runFor(2.2)
	local t = find("Line").Text
	assert(t:find("1:2[789]") and not t:find("1:30", 1, true), "countdown ticks: " .. t)
	local AudioController = require("src/client/Controllers/AudioController")
	Store._fx("event", { kind = "start", view = st.event, line = "Rush hour!", music = "upbeat" })
	assert(AudioController.eventMood == "upbeat", "upbeat music during the rush")
	local m = HUD.eventMessage({ kind = "end", summary = { served = 4, bonus = 22 }, line = "Phew!" })
	assert(m:find("4 guests", 1, true) and m:find("+22", 1, true), m)
	assert(HUD.eventMessage({ kind = "end", summary = { served = 0 } }):find("next one", 1, true))
	st.event = nil
	Store._apply(st)
	Store._fx("event", { kind = "end", summary = { served = 4, bonus = 22 } })
	assert(AudioController.eventMood == nil, "normal playlist after")
	assert(not coach.Visible, "banner hidden after the rush (tutorial done)")
	-- During the tutorial the coach keeps coaching even if an event were pushed.
	local tut = fakeState({ addins = {}, toppings = {}, sealed = false }, nil, { done = false, step = 2 })
	tut.event = st.event
	Store._apply(tut)
	assert(not find("Line").Text:find("Rush", 1, true), "tutorial coach wins")
	os.clock = realClock
end)

Mock.runFor(30) -- let deferred/delayed UI work (toasts, auto-close loop) run
for _, e in Mock.errors do failed += 1; print("FAIL (in thread) " .. e) end
local dep = {}
for k in Mock.deprecated do table.insert(dep, k) end
table.sort(dep)
print(string.format("\nAPI member/enum checks performed: %d", Mock.apiChecks))
if #dep > 0 then print("Deprecated APIs used: " .. table.concat(dep, ", ")) end
print(string.format("smoke: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("smoke failed")
end
