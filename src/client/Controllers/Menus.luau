--!strict
-- Modal menus: Recipe Book (collection), Upgrades, Decorate, Journal, Settings. One open at a time.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ingredients = require(Shared.Config.Ingredients)
local Recipes = require(Shared.Config.Recipes)
local Economy = require(Shared.Config.Economy)
local Employees = require(Shared.Config.Employees)
local EmployeeLogic = require(Shared.Logic.EmployeeLogic)
local Themes = require(Shared.Config.Themes)

local Theme = require(script.Parent.Theme)
local Store = require(script.Parent.Store)
local AudioController = require(script.Parent.AudioController)
local CupPreview = require(script.Parent.CupPreview)
local DevCommands = require(Shared.Logic.DevCommands)
local EconomyLogic = require(Shared.Logic.EconomyLogic)
local Version = require(Shared.Config.Version)
local Furniture = require(Shared.Config.Furniture)
local FurnitureLogic = require(Shared.Logic.FurnitureLogic)
local DecorMode = require(script.Parent.DecorMode)
local Customers = require(Shared.Config.Customers)
local JournalConfig = require(Shared.Config.Journal)
local Journal = require(Shared.Logic.Journal)
local CozyConfig = require(Shared.Config.Cozy)
local MenuConfig = require(Shared.Config.Menu)
local Cups = require(Shared.Config.Cups)

local Menus = {}
local root: Frame
local modal: Frame
local titleLabel: TextLabel
local body: ScrollingFrame
local currentMenu: string? = nil
local toastFn: (string, string?) -> () = function() end
local render: () -> () -- defined below; tabs re-render the open menu

local SHOP_ERRORS = { coins = "Not enough coins yet. Serve a few more drinks!", level = "Reach a higher shop level first!", owned = "You already have this!", max = "Your shop is fully expanded!", tier = "Expand your shop first so they have room to work!" }
local BUY_TOASTS = {
	recipe = "📖 New recipe learned! Customers can order it now.",
	upgrade = "🛠 Upgrade bought!",
	theme = "🎨 Your shop has a fresh new look!",
	expand = "🏡 Shop expanded! A second customer can wait in line, and your patio is open.",
	hire = "👋 Welcome to the team! Your new staff member is on shift.",
}
local EXPAND_TOASTS: { [number]: string } = {
	[2] = BUY_TOASTS.expand,
	[3] = "☕ Welcome to your Boba Café! A third guest can queue, and the pickup window is open for a Junior Barista.",
}

local function clear()
	for _, c in body:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function ingredientLine(r: any): string
	local parts = {}
	if r.tea then
		table.insert(parts, Ingredients.ById[r.tea].name)
	end
	for _, id in r.addins do
		table.insert(parts, Ingredients.ById[id].name)
	end
	for _, id in r.toppings do
		table.insert(parts, Ingredients.ById[id].name)
	end
	return table.concat(parts, " + ")
end

local function buy(kind: string, id: string, okToast: string?)
	local ok, err = Store.shop(kind, id)
	if ok then
		toastFn(okToast or BUY_TOASTS[kind] or "Done!", "Matcha")
		AudioController.play(if kind == "recipe" then "recipe_learned" else "upgrade")
	else
		AudioController.play("gentle_oops")
		toastFn(SHOP_ERRORS[err or ""] or "Couldn't buy that right now.", "Strawberry")
	end
end

local function card(height: number, order: number): Frame
	local f = Theme.panel({ Size = UDim2.new(1, -16, 0, height), BackgroundColor3 = Theme.C("Cream"), LayoutOrder = order })
	f.Parent = body
	return f
end

local function masteryText(e: any): string?
	local tier = EconomyLogic.masteryTier(Economy, e.made or 0)
	local nextDef = Economy.Mastery[tier + 1]
	local cur = Economy.Mastery[tier]
	if nextDef then
		return (if cur then cur.icon .. " " else "") .. (e.made or 0) .. "/" .. nextDef.made .. " to " .. nextDef.name
	end
	return cur and (cur.icon .. " " .. cur.name .. " master")
end

-- 0.7.2 menu summary for the Recipe Book header. Exposed for tests.
function Menus.menuSummary(menu: any): (string, string)
	local info = menu and menu.info or { size = 0, known = 0, focused = false }
	local title = string.format("📋 Your menu: %d of %d drinks", info.size, info.known)
	local sub
	if info.focused then
		sub = string.format("🎯 Focused menu: +%d%% XP on every drink. Add more drinks so more guests find their favourite.", math.floor(MenuConfig.FocusXpBonus * 100 + 0.5))
	elseif info.known > MenuConfig.FocusMax then
		sub = string.format("💛 Big menu: more guests find their favourite (+%d 🪙 tip). Keep %d or fewer for a Focused menu (+%d%% XP).",
			MenuConfig.FavoriteTip, MenuConfig.FocusMax, math.floor(MenuConfig.FocusXpBonus * 100 + 0.5))
	else
		sub = string.format("Guests only order drinks on your menu. Guests who find their favourite tip +%d 🪙.", MenuConfig.FavoriteTip)
	end
	return title, sub
end

local function menuToggle(parent: Instance, r: any, state: any)
	local off = state.menu and state.menu.off or {}
	local on = not off[r.id]
	local b = Theme.button(if on then "✓ On menu" else "＋ Add", if on then "Matcha" else "Stone", function()
		local ok, err = Store.shop(if on then "menuOff" else "menuOn", r.id)
		if ok then
			AudioController.play("furniture_place")
		else
			AudioController.play("gentle_oops")
			toastFn(if err == "min" then string.format("Keep at least %d drinks on your menu!", state.menu and state.menu.min or MenuConfig.Min) else "Couldn't change the menu right now.", "Strawberry")
		end
	end, { Name = "MenuToggle", Size = UDim2.fromOffset(100, 30), Position = UDim2.fromOffset(8, 88) })
	b.TextSize = 13
	b.ZIndex = 5
	b.Parent = parent
end

local function renderRecipes(state: any)
	local known, total = 0, 0
	local order = 0
	if state.menu then
		local mc = card(78, 0)
		mc.Name = "MenuCard"
		local t, sub = Menus.menuSummary(state.menu)
		Theme.label(t, 20, Theme.Heading, Theme.C("Ink"), { Name = "Title", Position = UDim2.fromOffset(14, 4), Size = UDim2.new(1, -28, 0, 28) }).Parent = mc
		Theme.label(sub, 13, Theme.Body, Theme.C("InkSoft"), { Name = "Sub", Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -28, 0, 38), TextWrapped = true }).Parent = mc
	end
	for _, tier in Recipes.Tiers do
		-- Section header: name, progress toward the collection, and its reward/title.
		local served, count = 0, 0
		for _, r in Recipes.List do
			if r.tier == tier.id then
				count += 1
				local e = state.recipes[r.id]
				if e and (e.made or 0) > 0 then
					served += 1
				end
			end
		end
		local col = Economy.Collections[tier.id]
		local done = state.collections and state.collections[tier.id]
		order += 1
		local header = Theme.label(string.format("%s %s  ·  %d/%d served", tier.icon, tier.name, served, count)
			.. (if col then (if done then "  ·  ✓ " .. col.title else "  ·  serve all: " .. col.title .. " +" .. col.reward .. " 🪙") else ""),
			18, Theme.Heading, Theme.C(if done then "Good" else "BrownSugar"), { Name = "Section_" .. tier.id, LayoutOrder = order, Size = UDim2.new(1, -16, 0, 30), TextTruncate = Enum.TextTruncate.AtEnd })
		header.Parent = body
		for _, r in Recipes.List do
			if r.tier ~= tier.id then
				continue
			end
			order += 1
			local e = state.recipes[r.id] or {}
			local isKnown = e.learned or e.discovered
			total += 1
			if isKnown then
				known += 1
			end
			local secretHidden = r.hidden and not e.discovered
			local c = card(124, order)
			c.Name = "Recipe_" .. r.id
			CupPreview.thumbnail(c, r, UDim2.fromOffset(100, 108), secretHidden or not isKnown).Position = UDim2.fromOffset(8, 8)
			if isKnown and r.unlockLevel <= state.level and state.menu then
				menuToggle(c, r, state)
			end
			local info = Instance.new("Frame")
			info.BackgroundTransparency = 1
			info.Position = UDim2.fromOffset(120, 8)
			info.Size = UDim2.new(1, -300, 1, -16)
			Theme.list(info, false, 2).VerticalAlignment = Enum.VerticalAlignment.Top
			info.Parent = c
			local special = state.special == r.id and isKnown
			Theme.label((if special then "⭐ " else "") .. (if secretHidden then "??? Secret Recipe" else r.name), 22, Theme.Heading, Theme.C("Ink"), { TextTruncate = Enum.TextTruncate.AtEnd }).Parent = info
			if secretHidden and state.hints and state.hints[r.id] then
				-- A Regular's gift: the exact recipe, still to be made at your stations.
				Theme.label("💌 A regular's tip: " .. ingredientLine(r), 15, Theme.Bold, Theme.C("Taro"), { Name = "RegularTip", Size = UDim2.new(1, 0, 0, 40) }).Parent = info
				Theme.label("Make it at your stations and seal it to discover it!", 13, Theme.Body, Theme.C("InkSoft"), { Size = UDim2.new(1, 0, 0, 34) }).Parent = info
			elseif secretHidden then
				Theme.label("Hint: " .. r.hint, 15, Theme.Body, Theme.C("BrownSugar"), { Size = UDim2.new(1, 0, 0, 40) }).Parent = info
				Theme.label("Experiment at your stations" .. (if r.unlockLevel > state.level then " (from Lv " .. r.unlockLevel .. ")" else "") .. ". Seal the right combo to discover it!", 13, Theme.Body, Theme.C("InkSoft"), { Size = UDim2.new(1, 0, 0, 34) }).Parent = info
			else
				Theme.label(ingredientLine(r), 15, Theme.Bold, Theme.C("BrownSugar")).Parent = info
				Theme.label(if special then "Today's special: +" .. math.floor(Economy.DailySpecial.coinBonus * 100 + 0.5) .. "% coins and XP!" else r.description, 14, Theme.Body,
					Theme.C(if special then "BrownSugar" else "InkSoft"), { Size = UDim2.new(1, 0, 0, 36) }).Parent = info
			end
			local side = Instance.new("Frame")
			side.BackgroundTransparency = 1
			side.AnchorPoint = Vector2.new(1, 0.5)
			side.Position = UDim2.new(1, -10, 0.5, 0)
			side.Size = UDim2.fromOffset(170, 108)
			Theme.list(side, false, 2, Enum.HorizontalAlignment.Center)
			side.Parent = c
			local function sideLabel(text: string, size: number, font: Enum.Font, color: string, name: string?)
				Theme.label(text, size, font, Theme.C(color), { Name = name or "Line", TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd }).Parent = side
			end
			if isKnown then
				local stars = string.rep("★", e.best or 0) .. string.rep("☆", 3 - (e.best or 0))
				sideLabel(stars, 22, Theme.Heading, "Gold")
				sideLabel("Made " .. (e.made or 0) .. "×  ·  Perfect " .. (e.perfect or 0), 13, Theme.Bold, "InkSoft", "Counts")
				sideLabel(masteryText(e) or "", 13, Theme.Bold, "BrownSugar", "Mastery")
				if e.bestTime then
					sideLabel("⏱ Best " .. e.bestTime .. "s", 13, Theme.Bold, "InkSoft", "BestTime")
				end
			elseif r.hidden then
				sideLabel("🔍 Secret", 18, Theme.Heading, "Taro")
			elseif r.unlockLevel > state.level then
				sideLabel("🔒 Reach Lv " .. r.unlockLevel, 17, Theme.Heading, "InkSoft")
				sideLabel("then " .. r.unlockCost .. " 🪙", 15, Theme.Bold, "InkSoft")
			else
				local can = state.coins >= r.unlockCost
				local b = Theme.button("Learn · " .. r.unlockCost .. " 🪙", if can then "Matcha" else "Stone", function()
					buy("recipe", r.id)
				end, { Size = UDim2.fromOffset(160, 50) })
				b.TextSize = 17
				b.Parent = side
				if not can then
					sideLabel("Need " .. (r.unlockCost - state.coins) .. " more", 13, Theme.Body, "InkSoft")
				end
			end
		end
	end
	titleLabel.Text = string.format("📖 Recipe Book  (%d/%d)", known, total)
end

local ARCHETYPES = {
	student = "🎒 Student", office = "💼 Office worker", tourist = "🧳 Tourist", tea_lover = "🍵 Tea enthusiast",
	regular = "🏡 Neighbour", foodie = "🍰 Foodie", vip = "👑 VIP",
}

-- A simple drawn portrait (skin, hair, eyes, smile) or a grey silhouette for guests not met yet.
local function portrait(parent: Instance, c: any, met: boolean, framed: string?): Frame
	local f = Instance.new("Frame")
	f.Name = "Portrait"
	f.Size = UDim2.fromOffset(96, 96)
	f.Position = UDim2.fromOffset(10, 10)
	f.BackgroundColor3 = Theme.C(if met then "CreamLight" else "Stone")
	Theme.corner(f, 48)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = if framed then 4 else 2
	stroke.Color = if framed == "best" then Theme.C("Strawberry") elseif framed == "regular" then Theme.C("Gold") else Theme.C("BrownSugar")
	stroke.Parent = f
	local function blob(name: string, color: Color3, pos: UDim2, size: UDim2, r: number)
		local b = Instance.new("Frame")
		b.Name = name
		b.BorderSizePixel = 0
		b.BackgroundColor3 = color
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = pos
		b.Size = size
		Theme.corner(b, r)
		b.Parent = f
		return b
	end
	local hex = function(h: string): Color3
		return Color3.fromHex(h)
	end
	local grey = Color3.fromRGB(150, 140, 135)
	blob("Shirt", if met then hex(c.shirt) else grey, UDim2.fromScale(0.5, 0.95), UDim2.fromOffset(70, 30), 14)
	local head = blob("Head", if met then hex(c.skin) else grey, UDim2.fromScale(0.5, 0.48), UDim2.fromOffset(56, 56), 28)
	blob("Hair", if met then hex(c.hair) else grey:Lerp(Color3.new(0, 0, 0), 0.2), UDim2.fromScale(0.5, 0.27), UDim2.fromOffset(60, 24), 12)
	if met then
		Theme.label("• ‿ •", 18, Theme.Heading, Theme.C("Ink"), { Name = "Face", TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromOffset(56, 22) }).Parent = f
		local acc = ({ glasses = "👓", beret = "🎨", hat = "👒", bow = "🎀", cap = "🧢", crown = "👑", headphones = "🎧" } :: any)[c.accessory or ""]
		if acc then
			Theme.label(acc, 22, Theme.Body, Theme.C("Ink"), { Name = "Accessory", TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(62, -4), Size = UDim2.fromOffset(32, 32) }).Parent = f
		end
	else
		Theme.label("?", 30, Theme.Heading, Theme.C("CreamLight"), { Name = "Face", TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(56, 40) }).Parent = head
	end
	f.Parent = parent
	return f
end

local function renderJournal(state: any)
	local metCount = 0
	local order = 0
	local journal = state.journal or {}
	for _, c in Customers do
		order += 1
		local e = journal[c.id] or { met = 0, served = 0, level = 0 }
		local met = (e.met or 0) > 0
		if met then
			metCount += 1
		end
		local lvl = e.level or 0
		local L = JournalConfig.Levels[lvl]
		local card0 = card(124, order)
		card0.Name = "Guest_" .. c.id
		portrait(card0, c, met, if lvl >= 4 then "best" elseif lvl >= JournalConfig.Regular.level then "regular" else nil)
		local info = Instance.new("Frame")
		info.BackgroundTransparency = 1
		info.Position = UDim2.fromOffset(120, 8)
		info.Size = UDim2.new(1, -310, 1, -16)
		Theme.list(info, false, 2).VerticalAlignment = Enum.VerticalAlignment.Top
		info.Parent = card0
		local vip = c.rarity == "rare"
		Theme.label(if met then c.name else "??? " .. (if vip then "A rare visitor" else "Not met yet"), 21, Theme.Heading, Theme.C(if vip and met then "BrownSugar" else "Ink"),
			{ Name = "Name", TextTruncate = Enum.TextTruncate.AtEnd }).Parent = info
		Theme.label(ARCHETYPES[c.archetype] or "", 14, Theme.Bold, Theme.C("InkSoft"), { Name = "Kind" }).Parent = info
		if met then
			local fav = Recipes.ById[c.favorites[1]]
			local favKnown = fav and (not fav.hidden or (state.recipes[fav.id] and state.recipes[fav.id].discovered))
			Theme.label("Favourite: " .. (if favKnown then fav.name else "a secret recipe…"), 15, Theme.Bold, Theme.C("BrownSugar"), { Name = "Favorite", TextTruncate = Enum.TextTruncate.AtEnd }).Parent = info
			Theme.label(c.bio or "", 13, Theme.Body, Theme.C("InkSoft"), { Name = "Bio", Size = UDim2.new(1, 0, 0, 34) }).Parent = info
		else
			Theme.label(if vip then "Rumour says someone fancy visits shops from Lv " .. (c.minLevel or 1) .. "." else "Keep serving: they'll visit someday!",
				14, Theme.Body, Theme.C("InkSoft"), { Name = "Bio", Size = UDim2.new(1, 0, 0, 40) }).Parent = info
		end
		local side = Instance.new("Frame")
		side.BackgroundTransparency = 1
		side.AnchorPoint = Vector2.new(1, 0.5)
		side.Position = UDim2.new(1, -10, 0.5, 0)
		side.Size = UDim2.fromOffset(180, 108)
		Theme.list(side, false, 2, Enum.HorizontalAlignment.Center)
		side.Parent = card0
		local function sideLabel(text: string, size: number, font: Enum.Font, color: string, name: string, h: number?)
			Theme.label(text, size, font, Theme.C(color), { Name = name, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, h or 20),
				TextTruncate = if h then nil else Enum.TextTruncate.AtEnd }).Parent = side
		end
		local hearts = string.rep("♥", math.max(lvl - 1, 0)) .. string.rep("♡", #JournalConfig.Levels - 1 - math.max(lvl - 1, 0))
		sideLabel(if L then L.icon .. " " .. L.name else "—", 16, Theme.Heading, if lvl >= 3 then "BrownSugar" else "Ink", "Level")
		sideLabel(hearts, 20, Theme.Heading, "Strawberry", "Hearts")
		sideLabel("Met " .. (e.met or 0) .. "×  ·  Served " .. (e.served or 0), 13, Theme.Bold, "InkSoft", "Counts")
		local nxt = Journal.nextReward(JournalConfig, { Furniture = Furniture, Recipes = Recipes, Cups = Cups }, c, lvl)
		local got = {}
		if state.titles and c.title and state.titles[c.title] then
			table.insert(got, "🏷 " .. c.title)
		end
		if state.photos and state.photos[c.id] then
			table.insert(got, "📸")
		end
		sideLabel(if nxt then "Next: " .. nxt else table.concat(got, "  "), 12, Theme.Body, "InkSoft", "Next", 36)
	end
	titleLabel.Text = string.format("📔 Customer Journal  (%d/%d met)", metCount, #Customers)
end

-- Ingredient Market (plaza): what's in your pantry and what unlocks next. Ingredients are free
-- once unlocked by level, so this is a browse-only catalogue (no purchases).
local CATEGORY_NAMES = { cup = "🥤 Cups", tea = "🍵 Tea bases", addin = "🥛 Milk & fruit", topping = "🧋 Toppings" }
local function renderMarket(state: any)
	titleLabel.Text = "🧺 Ingredient Market"
	local order = 0
	local have, total = 0, 0
	for _, cat in { "tea", "addin", "topping", "cup" } do
		order += 1
		Theme.label(CATEGORY_NAMES[cat], 18, Theme.Heading, Theme.C("BrownSugar"), { Name = "Section_" .. cat, LayoutOrder = order, Size = UDim2.new(1, -16, 0, 28) }).Parent = body
		order += 1
		local grid = Instance.new("Frame")
		grid.Name = "Grid_" .. cat
		grid.BackgroundTransparency = 1
		grid.LayoutOrder = order
		grid.Size = UDim2.new(1, -16, 0, 0)
		grid.AutomaticSize = Enum.AutomaticSize.Y
		local gl = Instance.new("UIGridLayout")
		gl.CellSize = UDim2.fromOffset(170, 54)
		gl.CellPadding = UDim2.fromOffset(8, 8)
		gl.SortOrder = Enum.SortOrder.LayoutOrder
		gl.Parent = grid
		grid.Parent = body
		for i, ing in Ingredients.List do
			if ing.category ~= cat then
				continue
			end
			total += 1
			local open = ing.unlockLevel <= state.level
			if open then
				have += 1
			end
			local cell = Theme.panel({ Name = "Ing_" .. ing.id, LayoutOrder = i, BackgroundColor3 = Theme.C(if open then "Cream" else "Stone") })
			Theme.label(ing.icon .. " " .. ing.name, 15, Theme.Bold, Theme.C("Ink"), { Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -16, 0, 24), TextTruncate = Enum.TextTruncate.AtEnd }).Parent = cell
			Theme.label(if open then "✓ In your pantry" else "🔒 Lv " .. ing.unlockLevel, 13, Theme.Body, Theme.C(if open then "Good" else "InkSoft"),
				{ Name = "Status", Position = UDim2.fromOffset(8, 28), Size = UDim2.new(1, -16, 0, 20) }).Parent = cell
			cell.Parent = grid
		end
	end
	titleLabel.Text = string.format("🧺 Ingredient Market  (%d/%d)", have, total)
end

local function renderUpgrades(state: any)
	titleLabel.Text = "🛠 Shop Upgrades"
	-- Shop expansion: the big savings goal.
	local nextTier = Economy.ShopTiers[(state.shopTier or 1) + 1]
	do
		local c = card(110, 0)
		c.BackgroundColor3 = Theme.C("Taro")
		Theme.label("🏡", 44, Theme.Heading, Theme.C("Ink"), { Size = UDim2.fromOffset(70, 90), Position = UDim2.fromOffset(10, 8), TextXAlignment = Enum.TextXAlignment.Center }).Parent = c
		local info = Instance.new("Frame")
		info.BackgroundTransparency = 1
		info.Position = UDim2.fromOffset(90, 10)
		info.Size = UDim2.new(1, -280, 1, -20)
		Theme.list(info, false, 2).VerticalAlignment = Enum.VerticalAlignment.Top
		info.Parent = c
		local current = Economy.ShopTiers[state.shopTier or 1]
		if nextTier then
			Theme.label("Expand: " .. nextTier.name, 22, Theme.Heading, Theme.C("Ink")).Parent = info
			Theme.label(nextTier.description, 15, Theme.Body, Theme.C("Ink"), { Size = UDim2.new(1, 0, 0, 40) }).Parent = info
		else
			Theme.label(current.name, 22, Theme.Heading, Theme.C("Ink")).Parent = info
			Theme.label("Fully expanded for now. More tiers are coming in future updates!", 15, Theme.Body, Theme.C("Ink"), { Size = UDim2.new(1, 0, 0, 40) }).Parent = info
		end
		local side = Instance.new("Frame")
		side.BackgroundTransparency = 1
		side.AnchorPoint = Vector2.new(1, 0.5)
		side.Position = UDim2.new(1, -10, 0.5, 0)
		side.Size = UDim2.fromOffset(170, 90)
		Theme.list(side, false, 4, Enum.HorizontalAlignment.Center)
		side.Parent = c
		if not nextTier then
			Theme.label("✓ Tier " .. current.tier, 20, Theme.Heading, Theme.C("Ink"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
		elseif nextTier.unlockLevel > state.level then
			Theme.label("🔒 Reach Lv " .. nextTier.unlockLevel, 17, Theme.Heading, Theme.C("Ink"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
			Theme.label("then " .. nextTier.cost .. " 🪙", 15, Theme.Bold, Theme.C("Ink"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
		else
			local can = state.coins >= nextTier.cost
			local b = Theme.button("Expand · " .. nextTier.cost .. " 🪙", if can then "Matcha" else "Stone", function()
				buy("expand", "next", EXPAND_TOASTS[nextTier.tier])
			end, { Size = UDim2.fromOffset(160, 50) })
			b.TextSize = 17
			b.Parent = side
			if not can then
				Theme.label(string.format("Saving: %d / %d", state.coins, nextTier.cost), 13, Theme.Bold, Theme.C("Ink"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
			end
		end
	end
	-- Staff (0.7.0): hired once, no wages.
	Theme.label("👩‍🍳 Staff", 22, Theme.Heading, Theme.C("Ink"), { Name = "StaffHeader", LayoutOrder = 1, Size = UDim2.new(1, -16, 0, 30) }).Parent = body
	for i, e in Employees.List do
		local c = card(96, 1 + i)
		c.Name = "Staff_" .. e.id
		Theme.label(e.icon, 44, Theme.Heading, Theme.C("Ink"), { Size = UDim2.fromOffset(70, 80), Position = UDim2.fromOffset(10, 8), TextXAlignment = Enum.TextXAlignment.Center }).Parent = c
		local info = Instance.new("Frame")
		info.BackgroundTransparency = 1
		info.Position = UDim2.fromOffset(90, 10)
		info.Size = UDim2.new(1, -280, 1, -20)
		Theme.list(info, false, 2).VerticalAlignment = Enum.VerticalAlignment.Top
		info.Parent = c
		Theme.label(e.npcName .. " · " .. e.name, 22, Theme.Heading, Theme.C("Ink")).Parent = info
		Theme.label(e.description, 15, Theme.Body, Theme.C("InkSoft"), { Size = UDim2.new(1, 0, 0, 40) }).Parent = info
		local side = Instance.new("Frame")
		side.BackgroundTransparency = 1
		side.AnchorPoint = Vector2.new(1, 0.5)
		side.Position = UDim2.new(1, -10, 0.5, 0)
		side.Size = UDim2.fromOffset(170, 80)
		Theme.list(side, false, 4, Enum.HorizontalAlignment.Center)
		side.Parent = c
		local _, why = EmployeeLogic.canHire(Employees, { employees = state.employees or {}, shopTier = state.shopTier or 1, coins = state.coins }, state.level, e.id)
		if why == "owned" then
			Theme.label("✓ On shift", 20, Theme.Heading, Theme.C("Good"), { Name = "Hired", TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
			local work = (state.staffWork or {})[e.id] or 0
			Theme.label(e.workLabel .. ": " .. work, 14, Theme.Bold, Theme.C("InkSoft"), { Name = "Work", TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
		elseif why == "tier" then
			local t = Economy.ShopTiers[e.tier]
			Theme.label("🔒 Needs the " .. t.name, 15, Theme.Heading, Theme.C("InkSoft"), { Size = UDim2.new(1, 0, 0, 44), TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
		elseif why == "level" then
			Theme.label("🔒 Reach Lv " .. e.unlockLevel, 17, Theme.Heading, Theme.C("InkSoft"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
		else
			local can = why == nil
			local b = Theme.button("Hire · " .. e.cost .. " 🪙", if can then "Matcha" else "Stone", function()
				buy("hire", e.id, "👋 " .. e.npcName .. " the " .. e.name .. " joined your shop!")
			end, { Name = "Hire", Size = UDim2.fromOffset(160, 50) })
			b.TextSize = 17
			b.Parent = side
		end
	end
	Theme.label("🛠 Upgrades", 22, Theme.Heading, Theme.C("Ink"), { LayoutOrder = 9, Size = UDim2.new(1, -16, 0, 30) }).Parent = body
	for i, u in Economy.Upgrades do
		local c = card(96, 10 + i)
		Theme.label(u.icon, 44, Theme.Heading, Theme.C("Ink"), { Size = UDim2.fromOffset(70, 80), Position = UDim2.fromOffset(10, 8), TextXAlignment = Enum.TextXAlignment.Center }).Parent = c
		local info = Instance.new("Frame")
		info.BackgroundTransparency = 1
		info.Position = UDim2.fromOffset(90, 10)
		info.Size = UDim2.new(1, -280, 1, -20)
		Theme.list(info, false, 2).VerticalAlignment = Enum.VerticalAlignment.Top
		info.Parent = c
		Theme.label(u.name, 22, Theme.Heading, Theme.C("Ink")).Parent = info
		Theme.label(u.description, 15, Theme.Body, Theme.C("InkSoft"), { Size = UDim2.new(1, 0, 0, 40) }).Parent = info
		local owned = state.upgrades[u.id] == true
		local side = Instance.new("Frame")
		side.BackgroundTransparency = 1
		side.AnchorPoint = Vector2.new(1, 0.5)
		side.Position = UDim2.new(1, -10, 0.5, 0)
		side.Size = UDim2.fromOffset(170, 80)
		Theme.list(side, false, 4, Enum.HorizontalAlignment.Center)
		side.Parent = c
		if owned then
			Theme.label("✓ Owned", 20, Theme.Heading, Theme.C("Good"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
		elseif u.unlockLevel > state.level then
			Theme.label("🔒 Reach Lv " .. u.unlockLevel, 17, Theme.Heading, Theme.C("InkSoft"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
		else
			local can = state.coins >= u.cost
			local b = Theme.button("Buy · " .. u.cost .. " 🪙", if can then "Matcha" else "Stone", function()
				buy("upgrade", u.id)
			end, { Size = UDim2.fromOffset(160, 50) })
			b.TextSize = 17
			b.Parent = side
		end
	end
	local note = Theme.label("More staff and bigger shops arrive in future updates. 🏡", 15, Theme.Body, Theme.C("InkSoft"), { LayoutOrder = 999, TextXAlignment = Enum.TextXAlignment.Center })
	note.Parent = body
end

local function renderThemes(state: any)
	local roles = { { "wall", "Walls" }, { "floor", "Floor" }, { "trim", "Trim" }, { "roof", "Roof" }, { "accent", "Accent" } }
	for i, t in Themes.List do
		local c = card(112, 10 + i)
		local info = Instance.new("Frame")
		info.BackgroundTransparency = 1
		info.Position = UDim2.fromOffset(14, 8)
		info.Size = UDim2.new(1, -200, 1, -16)
		Theme.list(info, false, 4).VerticalAlignment = Enum.VerticalAlignment.Top
		info.Parent = c
		Theme.label(t.name, 22, Theme.Heading, Theme.C("Ink")).Parent = info
		Theme.label(t.description, 14, Theme.Body, Theme.C("InkSoft")).Parent = info
		local swatches = Instance.new("Frame")
		swatches.BackgroundTransparency = 1
		swatches.Size = UDim2.new(1, 0, 0, 36)
		Theme.list(swatches, true, 6)
		swatches.Parent = info
		for j, role in roles do
			local hex = (t.colors :: any)[role[1]] or "#F4B8C8"
			local sw = Instance.new("TextLabel")
			sw.Size = UDim2.fromOffset(62, 32)
			sw.BackgroundColor3 = Theme.C(hex)
			sw.Text = role[2]
			sw.Font = Theme.Bold
			sw.TextSize = 11
			sw.TextColor3 = Theme.C("Ink")
			sw.LayoutOrder = j
			Theme.corner(sw, 8)
			Theme.stroke(sw, Theme.C("BrownSugar"), 1)
			sw.Parent = swatches
		end
		local side = Instance.new("Frame")
		side.BackgroundTransparency = 1
		side.AnchorPoint = Vector2.new(1, 0.5)
		side.Position = UDim2.new(1, -10, 0.5, 0)
		side.Size = UDim2.fromOffset(170, 90)
		Theme.list(side, false, 4, Enum.HorizontalAlignment.Center)
		side.Parent = c
		local owned = t.cost == 0 or (state.ownedCosmetics and state.ownedCosmetics[t.id])
		if state.theme == t.id then
			Theme.label("✓ In use", 20, Theme.Heading, Theme.C("Good"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
		elseif owned then
			Theme.button("Use theme", "Cream", function()
				buy("theme", t.id)
			end, { Size = UDim2.fromOffset(160, 50) }).Parent = side
		elseif t.unlockLevel > state.level then
			Theme.label("🔒 Reach Lv " .. t.unlockLevel, 17, Theme.Heading, Theme.C("InkSoft"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
			Theme.label("then " .. t.cost .. " 🪙", 15, Theme.Bold, Theme.C("InkSoft"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
		else
			local can = state.coins >= t.cost
			local b = Theme.button("Buy · " .. t.cost .. " 🪙", if can then "Matcha" else "Stone", function()
				buy("theme", t.id)
			end, { Size = UDim2.fromOffset(160, 50) })
			b.TextSize = 17
			b.Parent = side
		end
	end
	Theme.label("Themes recolor your walls, floor, trim, roof and awning. Buy once, switch anytime for free.", 14, Theme.Body, Theme.C("InkSoft"), { LayoutOrder = 999, TextXAlignment = Enum.TextXAlignment.Center }).Parent = body
end


-- ---------------------------------------------------------------- Decorate (0.6.0)
local decorTab = "furniture"
local furnitureCat = "tables"
local nameDraft: string? = nil
local NAME_ERRORS = {
	name_short = "Names need at least 3 letters.",
	name_long = "Keep it to 20 letters or fewer.",
	name_chars = "Use letters, numbers, spaces and ' & - ! . only.",
	name_filtered = "That name isn't allowed. Try another one!",
	filter_unavailable = "Names can't be checked right now — try again later.",
	rename_cooldown = "You just renamed your café. Try again in a little while.",
	slow_down = "Whoa, slow down a little!",
}
-- Safe name ideas (no typing needed).
local NAME_A = { "Sunny", "Mochi", "Cozy", "Little", "Dreamy", "Sweet", "Cloud", "Honey", "Starlight", "Petal" }
local NAME_B = { "Sips", "Boba Bar", "Tea House", "Pearl Café", "Cup Corner", "Brew Nook", "Tea Garden", "Boba Den" }

local function chipRow(order: number, height: number): Frame
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, -16, 0, height)
	row.LayoutOrder = order
	Theme.list(row, true, 6, Enum.HorizontalAlignment.Center)
	row.Parent = body
	return row
end

local function decorButton(text: string, color: string, fn: () -> (), w: number, h: number, order: number, parent: Instance): TextButton
	local b = Theme.button(text, color, fn, { Size = UDim2.fromOffset(w, h), LayoutOrder = order })
	b.TextSize = math.min(b.TextSize, 16)
	b.Parent = parent
	return b
end

local function startDecor(itemId: string?)
	Menus.close()
	DecorMode.start(itemId, function()
		Menus.open("themes")
	end)
end

local FINISH_LABELS = { floor = "🟫 Floor", wall = "🧱 Walls", accent = "🎀 Awning & trim (outside)", roof = "🏠 Roof (outside)", apron = "👕 Barista apron" }

-- 0.7.1 Cozy card text: (title, perks, hint). Exposed for tests.
function Menus.cozyLines(cozy: any): (string, string, string)
	local stars = string.rep("★", cozy.level) .. string.rep("☆", #CozyConfig.Levels - 1 - cozy.level)
	local title = string.format("%s Cozy rating: %s %s", cozy.icon, cozy.name, stars)
	local perks = if cozy.level > 0
		then string.format("%d pts · guests tip +%d 🪙 on good drinks and wait +%gs", cozy.score, cozy.tip, cozy.patience)
		else string.format("%d pts · decorate to earn bigger tips and more patient guests", cozy.score)
	if cozy.nextAt then
		perks ..= string.format(" · next level at %d", cozy.nextAt)
	end
	local h = cozy.hint or {}
	local hint
	if h.kind == "category" then
		local cat = nil
		for _, c in Furniture.Categories do
			if c.id == h.id then cat = c end
		end
		hint = string.format("💡 Next: add something from %s %s (+%d)", cat and cat.icon or "", cat and cat.name or h.id, h.points)
	elseif h.kind == "finish" then
		hint = string.format("💡 Next: pick your own %s in Paint (+%d)", (FINISH_LABELS[h.id] or h.id):gsub("^%S+ ", ""):gsub(" %(outside%)", ""), h.points)
	elseif h.kind == "set" then
		local th = nil
		for _, t in Furniture.Themes do
			if t.id == h.id then th = t end
		end
		hint = string.format("💡 Next: %d more %s piece%s for a matching set (+%d)", h.need or 1, th and th.name or h.id, if (h.need or 1) == 1 then "" else "s", h.points)
	elseif h.kind == "theme" then
		hint = string.format("💡 Next: try a shop theme in Themes (+%d)", h.points)
	elseif h.kind == "cup" then
		hint = string.format("💡 Next: pick a cup design in Cups (+%d)", h.points)
	else
		hint = "💡 Every kind of piece is here! A second copy of a piece still adds points."
	end
	return title, perks, hint
end

local function cozyCard(state: any, order: number)
	local cozy = state.cozy
	if not cozy then
		return
	end
	local c = card(96, order)
	c.Name = "CozyCard"
	local title, perks, hint = Menus.cozyLines(cozy)
	Theme.label(title, 19, Theme.Heading, Theme.C("Ink"), { Name = "Title", Position = UDim2.fromOffset(14, 4), Size = UDim2.new(1, -28, 0, 28) }).Parent = c
	Theme.label(perks, 13, Theme.Body, Theme.C("InkSoft"), { Name = "Perks", Position = UDim2.fromOffset(14, 32), Size = UDim2.new(1, -28, 0, 30), TextWrapped = true }).Parent = c
	Theme.label(hint, 14, Theme.Bold, Theme.C("BrownSugar"), { Name = "Hint", Position = UDim2.fromOffset(14, 64), Size = UDim2.new(1, -28, 0, 26), TextWrapped = true }).Parent = c
	-- Progress bar towards the next level.
	if cozy.nextAt then
		local prevAt = CozyConfig.Levels[cozy.level + 1].at
		local bar = Instance.new("Frame")
		bar.BackgroundColor3 = Theme.C("CreamLight")
		bar.AnchorPoint = Vector2.new(0, 1)
		bar.Position = UDim2.new(0, 14, 1, -4)
		bar.Size = UDim2.new(1, -28, 0, 5)
		Theme.corner(bar, 3)
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.BackgroundColor3 = Theme.C("Matcha")
		fill.Size = UDim2.fromScale(math.clamp((cozy.score - prevAt) / (cozy.nextAt - prevAt), 0, 1), 1)
		Theme.corner(fill, 3)
		fill.Parent = bar
		bar.Parent = c
	end
end

local function renderFurniture(state: any)
	local fur = state.furniture or { owned = {}, placed = {} }
	cozyCard(state, 3)
	local cats = chipRow(2, 40)
	for i, c in Furniture.Categories do
		local on = c.id == furnitureCat
		decorButton(c.icon .. " " .. c.name, if on then "Taro" else "Cream", function()
			furnitureCat = c.id
			render()
		end, 86, 38, i, cats)
	end
	local top = card(64, 4)
	Theme.label(string.format("🏡 %d / %d pieces placed", #fur.placed, Furniture.MaxPlaced), 18, Theme.Heading, Theme.C("Ink"),
		{ Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -230, 1, 0) }).Parent = top
	Theme.button("✋ Arrange café", "Matcha", function() startDecor(nil) end,
		{ Name = "Arrange", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(200, 50) }).Parent = top
	local grid = Instance.new("Frame")
	grid.Name = "FurnitureGrid"
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.new(1, -16, 0, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.LayoutOrder = 5
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.fromOffset(176, 150)
	gl.CellPadding = UDim2.fromOffset(8, 8)
	gl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = grid
	grid.Parent = body
	local themeById = {}
	for _, t in Furniture.Themes do themeById[t.id] = t end
	local n = 0
	for _, it in Furniture.List do
		if it.category == furnitureCat then
			n += 1
			local c = Theme.panel({ Name = it.id, BackgroundColor3 = Theme.C("Cream"), LayoutOrder = n })
			c.Parent = grid
			local th = themeById[it.theme]
			local dot = Instance.new("Frame")
			dot.Size = UDim2.fromOffset(14, 14)
			dot.Position = UDim2.fromOffset(10, 12)
			dot.BackgroundColor3 = Theme.C(th.color)
			Theme.corner(dot, 7)
			dot.Parent = c
			Theme.label(it.name, 16, Theme.Heading, Theme.C("Ink"), { Position = UDim2.fromOffset(30, 4), Size = UDim2.new(1, -36, 0, 30), TextWrapped = true }).Parent = c
			Theme.label(th.name .. " · " .. it.w * 2 .. "×" .. it.d * 2, 12, Theme.Body, Theme.C("InkSoft"), { Position = UDim2.fromOffset(10, 34), Size = UDim2.new(1, -20, 0, 18) }).Parent = c
			local stored = FurnitureLogic.inStorage(fur.owned, fur.placed, it.id)
			local owned = fur.owned[it.id] or 0
			Theme.label(if owned > 0 then string.format("📦 %d in storage · %d owned", stored, owned) else "Not owned yet", 12, Theme.Bold, Theme.C("BrownSugar"),
				{ Name = "Storage", Position = UDim2.fromOffset(10, 54), Size = UDim2.new(1, -20, 0, 18) }).Parent = c
			local btns = Instance.new("Frame")
			btns.BackgroundTransparency = 1
			btns.Position = UDim2.new(0, 6, 1, -56)
			btns.Size = UDim2.new(1, -12, 0, 50)
			Theme.list(btns, true, 6, Enum.HorizontalAlignment.Center)
			btns.Parent = c
			if stored > 0 then
				decorButton("Place", "Matcha", function() startDecor(it.id) end, 76, 46, 1, btns).Name = "Place"
			end
			if it.unlockLevel > state.level then
				Theme.label("🔒 Lv " .. it.unlockLevel, 15, Theme.Heading, Theme.C("InkSoft"), { Size = UDim2.fromOffset(90, 46), LayoutOrder = 2, TextXAlignment = Enum.TextXAlignment.Center }).Parent = btns
			elseif owned < Furniture.MaxOwnedEach then
				decorButton((if stored > 0 then "+" else "Buy ") .. it.price .. " 🪙", if state.coins >= it.price then "Taro" else "Stone", function()
					local ok, err = Store.decor("buy", it.id)
					if ok then
						AudioController.play("upgrade")
						toastFn("🛋 " .. it.name .. " is in your storage!", "Matcha")
					else
						AudioController.play("gentle_oops")
						toastFn(DecorMode.Errors[err or ""] or "Couldn't buy that right now.", "Strawberry")
					end
				end, if stored > 0 then 82 else 150, 46, 2, btns).Name = "Buy"
			end
		end
	end
	Theme.label("Mix pieces from any theme. Furniture goes in your front yard or the window corner, never on customer paths, seats or doors.",
		13, Theme.Body, Theme.C("InkSoft"), { LayoutOrder = 999, TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, Size = UDim2.new(1, -24, 0, 36) }).Parent = body
end

local function renderFinishes(state: any)
	local finish = state.finish or {}
	local labels = FINISH_LABELS
	cozyCard(state, 1)
	for i, kind in { "floor", "wall", "accent", "roof", "apron" } do
		local c = card(120, 10 + i)
		Theme.label(labels[kind], 20, Theme.Heading, Theme.C("Ink"), { Position = UDim2.fromOffset(14, 4), Size = UDim2.new(1, -20, 0, 30) }).Parent = c
		local row = Instance.new("Frame")
		row.Name = kind
		row.BackgroundTransparency = 1
		row.Position = UDim2.fromOffset(8, 38)
		row.Size = UDim2.new(1, -16, 0, 74)
		Theme.list(row, true, 6, Enum.HorizontalAlignment.Center)
		row.Parent = c
		for j, opt in Furniture.Finishes[kind] do
			local on = (finish[kind] or Furniture.Finishes[kind][1].id) == opt.id
			local b = Theme.button((if on then "✓ " else "") .. opt.name, "Cream", function()
				local ok, err = Store.decor("finish", kind, opt.id)
				if ok then
					AudioController.play("furniture_place")
				else
					toastFn(DecorMode.Errors[err or ""] or "Couldn't change that right now.", "Strawberry")
				end
			end, { Name = opt.id, Size = UDim2.fromOffset(92, 70), LayoutOrder = j })
			b.TextSize = 12
			b.TextWrapped = true
			if opt.color then
				b.BackgroundColor3 = Theme.C(opt.color)
			end
			if on then
				Theme.stroke(b, Theme.C("Ink"), 3)
			end
			b.Parent = row
		end
	end
	Theme.label("Paint goes on top of your shop theme, and changing it is free. Outside colours are seen by every visitor.", 13, Theme.Body, Theme.C("InkSoft"),
		{ LayoutOrder = 999, TextXAlignment = Enum.TextXAlignment.Center }).Parent = body
end

-- 0.7.2 cup designs: a little drawn cup with the sleeve colour and pattern.
local PATTERN_TEXT = { dots = "•  •  •", stars = "✦  ✦", hearts = "♥  ♥", band = "", stripes = "" }
local function cupSwatch(parent: Instance, d: any)
	local cup = Instance.new("Frame")
	cup.Name = "Swatch"
	cup.Size = UDim2.fromOffset(44, 58)
	cup.Position = UDim2.fromOffset(10, 10)
	cup.BackgroundColor3 = Theme.C("CreamLight")
	Theme.corner(cup, 8)
	Theme.stroke(cup, Theme.C("BrownSugar"), 2)
	cup.Parent = parent
	local lid = Instance.new("Frame")
	lid.Size = UDim2.new(1, 6, 0, 6)
	lid.Position = UDim2.fromOffset(-3, -4)
	lid.BackgroundColor3 = Theme.C("Strawberry")
	Theme.corner(lid, 3)
	lid.Parent = cup
	if d.sleeve then
		local band = Instance.new("Frame")
		band.Name = "Sleeve"
		band.Size = UDim2.new(1, 0, 0, 22)
		band.Position = UDim2.fromOffset(0, 20)
		band.BorderSizePixel = 0
		band.BackgroundColor3 = Theme.C(d.sleeve)
		band.Parent = cup
		local accent = Theme.C(d.accent or "#FFFFFF")
		if d.pattern == "band" or d.pattern == "stripes" then
			for i, y in (if d.pattern == "band" then { 8 } else { 3, 15 }) do
				local r = Instance.new("Frame")
				r.Name = "Ring" .. i
				r.BorderSizePixel = 0
				r.Size = UDim2.new(1, 0, 0, if d.pattern == "band" then 6 else 4)
				r.Position = UDim2.fromOffset(0, y)
				r.BackgroundColor3 = accent
				r.Parent = band
			end
		else
			Theme.label(PATTERN_TEXT[d.pattern or ""] or "", 12, Theme.Heading, accent, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center }).Parent = band
		end
	end
	return cup
end

local CUP_ERRORS = { owned = "You already have that cup!", gift_only = "That cup is a gift from a Best Friend in your Journal.", locked = "Reach a higher level first!",
	not_enough_coins = "Not enough coins yet. Serve a few more drinks!", not_owned = "Get that cup first!" }

local function renderCups(state: any)
	local cups = state.cups or { owned = { plain = true }, equipped = "plain" }
	local info = card(56, 3)
	Theme.label("🥤 Every drink you make wears your cup design: in your hand, in previews and when guests carry it away.", 14, Theme.Body, Theme.C("Ink"),
		{ Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 1, 0), TextWrapped = true }).Parent = info
	local grid = Instance.new("Frame")
	grid.Name = "CupGrid"
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.new(1, -16, 0, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.LayoutOrder = 4
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.fromOffset(176, 132)
	gl.CellPadding = UDim2.fromOffset(8, 8)
	gl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = grid
	grid.Parent = body
	local nameOf = {}
	for _, c in Customers do nameOf[c.id] = c.name end
	for i, d in Cups.Designs do
		local owned = cups.owned[d.id] == true
		local c = Theme.panel({ Name = "Cup_" .. d.id, BackgroundColor3 = Theme.C(if cups.equipped == d.id then "CreamLight" else "Cream"), LayoutOrder = i })
		c.Parent = grid
		if cups.equipped == d.id then
			Theme.stroke(c, Theme.C("Matcha"), 3)
		end
		cupSwatch(c, d)
		Theme.label(d.name, 15, Theme.Heading, Theme.C("Ink"), { Position = UDim2.fromOffset(62, 8), Size = UDim2.new(1, -68, 0, 40), TextWrapped = true }).Parent = c
		local status
		if cups.equipped == d.id then
			status = "✓ Using"
		elseif owned then
			status = "Owned"
		elseif d.from then
			status = "💌 Best Friends with " .. (nameOf[d.from] or "a guest")
		elseif (d.level or 1) > state.level then
			status = "🔒 Lv " .. (d.level or 1)
		else
			status = d.price .. " 🪙"
		end
		Theme.label(status, 12, Theme.Bold, Theme.C(if d.from and not owned then "Taro" else "BrownSugar"), { Name = "Status", Position = UDim2.fromOffset(62, 48), Size = UDim2.new(1, -68, 0, 30), TextWrapped = true }).Parent = c
		local action, label, color = nil, nil, "Cream"
		if owned and cups.equipped ~= d.id then
			action, label, color = "cup", "Use", "Matcha"
		elseif not owned and not d.from and (d.level or 1) <= state.level then
			action, label, color = "cupbuy", "Buy · " .. d.price .. " 🪙", if state.coins >= (d.price or 0) then "Taro" else "Stone"
		end
		if action then
			local b = Theme.button(label, color, function()
				local ok, err = Store.decor(action, d.id)
				if ok then
					AudioController.play(if action == "cupbuy" then "upgrade" else "furniture_place")
					toastFn(if action == "cupbuy" then "🥤 New cup design: " .. d.name .. "!" else "🥤 Now using " .. d.name .. ".", "Matcha")
				else
					AudioController.play("gentle_oops")
					toastFn(CUP_ERRORS[err or ""] or "Couldn't do that right now.", "Strawberry")
				end
			end, { Name = if action == "cup" then "Use" else "Buy", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.fromOffset(150, 40) })
			b.TextSize = 15
			b.Parent = c
		end
	end
end

local function renderName(state: any)
	local plotName = ""
	local world = workspace:FindFirstChild("BobaWorld")
	local plot = world and world:FindFirstChild("Plots") and world.Plots:FindFirstChild("Plot" .. tostring(state.plotId))
	if plot then
		plotName = plot:GetAttribute("CafeName") or ""
	end
	local c = card(250, 11)
	Theme.label("Name your café", 22, Theme.Heading, Theme.C("Ink"), { Position = UDim2.fromOffset(14, 4), Size = UDim2.new(1, -20, 0, 32) }).Parent = c
	Theme.label("Sign now: " .. (if plotName ~= "" then plotName else "(your name)'s Boba"), 15, Theme.Body, Theme.C("InkSoft"),
		{ Name = "Current", Position = UDim2.fromOffset(14, 36), Size = UDim2.new(1, -20, 0, 22) }).Parent = c
	local box = Instance.new("TextBox")
	box.Name = "NameBox"
	box.Size = UDim2.new(1, -28, 0, 50)
	box.Position = UDim2.fromOffset(14, 66)
	box.BackgroundColor3 = Theme.C("CreamLight")
	box.Font = Theme.Heading
	box.TextSize = 22
	box.TextColor3 = Theme.C("Ink")
	box.PlaceholderText = "e.g. Mochi Moon"
	box.PlaceholderColor3 = Theme.C("InkSoft")
	box.ClearTextOnFocus = false
	box.Text = nameDraft or ""
	Theme.corner(box, 10)
	Theme.stroke(box, Theme.C("BrownSugar"), 2)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if #box.Text > Furniture.Name.max then
			box.Text = box.Text:sub(1, Furniture.Name.max) -- hard cap while typing
		end
		nameDraft = box.Text
	end)
	box.Parent = c
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(0, 128)
	row.Size = UDim2.new(1, 0, 0, 56)
	Theme.list(row, true, 10, Enum.HorizontalAlignment.Center)
	row.Parent = c
	decorButton("🎲 Idea", "Taro", function()
		nameDraft = NAME_A[math.random(1, #NAME_A)] .. " " .. NAME_B[math.random(1, #NAME_B)]
		box.Text = nameDraft :: string
	end, 130, 52, 1, row).Name = "Idea"
	decorButton("✓ Save name", "Matcha", function()
		local ok, err = Store.decor("name", box.Text)
		if ok then
			nameDraft = nil
			AudioController.play("recipe_learned")
			toastFn("🪧 Your sign has been updated!", "Matcha")
		else
			AudioController.play("gentle_oops")
			toastFn(NAME_ERRORS[err or ""] or "Couldn't save that name.", "Strawberry")
		end
	end, 170, 52, 2, row).Name = "SaveName"
	decorButton("Reset", "Cream", function()
		local ok, err = Store.decor("name", "")
		if not ok then
			toastFn(NAME_ERRORS[err or ""] or "Couldn't reset right now.", "Strawberry")
		end
	end, 110, 52, 3, row)
	Theme.label("Everyone in the server sees your sign, so Roblox checks every name first. 3–20 letters.", 13, Theme.Body, Theme.C("InkSoft"),
		{ Position = UDim2.fromOffset(14, 196), Size = UDim2.new(1, -28, 0, 44), TextWrapped = true }).Parent = c
end

local function renderDecorate(state: any)
	titleLabel.Text = "🎨 Decorate"
	local tabs = chipRow(1, 50)
	tabs.Name = "DecorTabs"
	for i, t in { { "furniture", "🛋 Furniture" }, { "themes", "🎨 Themes" }, { "finishes", "🖌 Paint" }, { "cups", "🥤 Cups" }, { "name", "🪧 Name" } } do
		decorButton(t[2], if decorTab == t[1] then "Strawberry" else "Cream", function()
			decorTab = t[1]
			body.CanvasPosition = Vector2.zero
			render()
		end, 136, 46, i, tabs).Name = "Tab_" .. t[1]
	end
	if decorTab == "themes" then
		renderThemes(state)
	elseif decorTab == "finishes" then
		renderFinishes(state)
	elseif decorTab == "name" then
		renderName(state)
	elseif decorTab == "cups" then
		renderCups(state)
	else
		renderFurniture(state)
	end
end

function Menus.decorTab(tab: string)
	decorTab = tab
	render()
end

local pendingSettings: any = nil
local function renderSettings(state: any)
	titleLabel.Text = "⚙ Settings"
	local s = pendingSettings or table.clone(state.settings)
	pendingSettings = s
	local function push()
		AudioController.setVolumes(s.music, s.sfx, s.ambience or 0.7)
		Theme.reducedMotion = s.reducedMotion
		Store.sendSettings(s)
	end
	local function volumeRow(key: string, label: string, order: number)
		local c = card(80, order)
		Theme.label(label, 22, Theme.Heading, Theme.C("Ink"), { Position = UDim2.fromOffset(16, 0), Size = UDim2.new(0, 200, 1, 0) }).Parent = c
		local valueLabel = Theme.label(math.floor(s[key] * 100 + 0.5) .. "%", 22, Theme.Heading, Theme.C("BrownSugar"), {
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -78, 0.5, 0), Size = UDim2.fromOffset(80, 40), TextXAlignment = Enum.TextXAlignment.Center })
		valueLabel.Parent = c
		local function step(d: number)
			s[key] = math.clamp(math.floor((s[key] + d) * 10 + 0.5) / 10, 0, 1)
			valueLabel.Text = math.floor(s[key] * 100 + 0.5) .. "%"
			push()
		end
		Theme.button("−", "Cream", function() step(-0.1) end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -166, 0.5, 0), Size = UDim2.fromOffset(56, 52) }).Parent = c
		Theme.button("+", "Cream", function() step(0.1) end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(56, 52) }).Parent = c
	end
	s.ambience = s.ambience or 0.7
	volumeRow("music", "🎵 Music", 1)
	volumeRow("sfx", "🔔 Sound effects", 2)
	volumeRow("ambience", "🌧 Ambience", 3)
	local c = card(80, 4)
	Theme.label("🌙 Reduced motion", 22, Theme.Heading, Theme.C("Ink"), { Position = UDim2.fromOffset(16, 0), Size = UDim2.new(0, 260, 1, 0) }).Parent = c
	local toggle: TextButton
	toggle = Theme.button(if s.reducedMotion then "On" else "Off", if s.reducedMotion then "Matcha" else "Cream", function()
		s.reducedMotion = not s.reducedMotion
		toggle.Text = if s.reducedMotion then "On" else "Off"
		toggle.BackgroundColor3 = Theme.C(if s.reducedMotion then "Matcha" else "Cream")
		push()
	end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(100, 52) })
	toggle.Parent = c
	-- The tutorial's skip lives here (not on screen) so the first minute shows one thing at a time.
	if state.tutorial and not state.tutorial.done then
		local t = card(80, 5)
		Theme.label("🎓 Tutorial", 22, Theme.Heading, Theme.C("Ink"), { Position = UDim2.fromOffset(16, 0), Size = UDim2.new(0, 200, 1, 0) }).Parent = t
		Theme.button("Skip tutorial", "Cream", function()
			Store.tutorial("skip")
			Menus.close()
		end, { Name = "SkipTutorial", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(170, 52) }).Parent = t
	end
	if state.memoryOnly then
		local warn = Theme.label("⚠ Test mode: saving is off on this server (Studio API access disabled).", 15, Theme.Bold, Theme.C("Warn"), { LayoutOrder = 9 })
		warn.Parent = body
	end
	Theme.label(Version.GameName .. " · Brew happiness, one cup at a time.", 14, Theme.Body, Theme.C("InkSoft"), { LayoutOrder = 10, TextXAlignment = Enum.TextXAlignment.Center }).Parent = body
	Theme.label("Version " .. Version.Version .. " (" .. Version.Channel .. ")", 13, Theme.Bold, Theme.C("InkSoft"), { Name = "VersionLabel", LayoutOrder = 11, TextXAlignment = Enum.TextXAlignment.Center }).Parent = body

	-- Studio test tools: the server only creates this remote inside Roblox Studio.
	local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("BobaRemotes")
	local dev = remotes and remotes:FindFirstChild("Dev") :: RemoteFunction?
	if dev then
		Theme.label("🧪 Studio test tools (never shown in the live game)", 18, Theme.Heading, Theme.C("BrownSugar"), { LayoutOrder = 20 }).Parent = body
		local box = card(124, 21)
		Theme.pad(box, 10)
		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(160, 46)
		grid.CellPadding = UDim2.fromOffset(8, 8)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = box
		for i, c in DevCommands.List do
			local armed = false
			local b: TextButton
			b = Theme.button(c.label, if c.id == "reset" then "Strawberry" else "Cream", function()
				if c.id == "reset" and not armed then
					armed = true
					b.Text = "Tap again to wipe"
					return
				end
				armed = false
				b.Text = c.label
				local ok, msg = dev:InvokeServer(c.id)
				toastFn(msg or (if ok then "Done" else "Failed"), if ok then "Matcha" else "Strawberry")
			end, { LayoutOrder = i })
			b.TextSize = 16
			b.Parent = box
		end
	end
end

function render()
	if not currentMenu or not Store.state then
		return
	end
	local y = body.CanvasPosition.Y
	clear()
	if currentMenu == "recipes" then
		renderRecipes(Store.state)
	elseif currentMenu == "upgrades" then
		renderUpgrades(Store.state)
	elseif currentMenu == "themes" then
		renderDecorate(Store.state)
	elseif currentMenu == "market" then
		renderMarket(Store.state)
	elseif currentMenu == "journal" then
		renderJournal(Store.state)
	elseif currentMenu == "settings" then
		renderSettings(Store.state)
	end
	task.defer(function()
		body.CanvasPosition = Vector2.new(0, y)
	end)
end

function Menus.open(name: string)
	if currentMenu == name then
		Menus.close()
		return
	end
	currentMenu = name
	pendingSettings = nil
	modal.Visible = true
	body.CanvasPosition = Vector2.zero
	Theme.pop(modal)
	AudioController.play(if name == "recipes" or name == "journal" then "book_open" else "ui_open")
	render()
end

function Menus.close()
	currentMenu = nil
	modal.Visible = false
end

function Menus.init(r: Frame, toast: (string, string?) -> ())
	root = r
	toastFn = toast
	modal = Theme.panel({ Name = "Menu", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 780, 1, -30), Visible = false, ZIndex = 10 })
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(780, 520)
	limit.Parent = modal
	Theme.pad(modal, 14)
	titleLabel = Theme.label("", 28, Theme.Heading, Theme.C("Ink"), { Size = UDim2.new(1, -60, 0, 40) })
	titleLabel.Parent = modal
	Theme.button("✕", "Strawberry", Menus.close, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, -2), Size = UDim2.fromOffset(52, 52) }).Parent = modal
	body = Instance.new("ScrollingFrame")
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(0, 56)
	body.Size = UDim2.new(1, 0, 1, -56)
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new()
	body.ScrollBarThickness = 8
	body.ScrollBarImageColor3 = Theme.C("BrownSugar")
	local l = Theme.list(body, false, 10, Enum.HorizontalAlignment.Center)
	l.VerticalAlignment = Enum.VerticalAlignment.Top
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.Parent = body
	body.Parent = modal
	modal.Parent = root
	DecorMode.init(root, toast)
	Store.onChange(function()
		if currentMenu ~= "settings" and not (currentMenu == "themes" and decorTab == "name") then
			render()
		end
	end)
end

return Menus
