-- Headless END-TO-END server run: a player joins, gets a shop, a customer orders, the player
-- walks to each station and calls the real remote handlers, serves, and gets rewarded.
-- Also exercises exploits (wrong shop, spam serve, bad args). Uses RobloxMock (API-validated).
local Mock = require("tests/smoke/RobloxMock")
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
	if ok then passed += 1; print("ok   " .. name) else failed += 1; print("FAIL " .. name .. "\n     " .. tostring(err)) end
end

-- Boot the real server
local Net = require("src/shared/Net")
Net.setupServer()
local names = { "PlayerDataService", "WorldService", "AtmosphereService", "BobaAnalytics", "CustomerService", "OrderService", "FurnitureService", "EmployeeService", "EventService", "PlazaService", "PurchaseService", "DevService" }
local S = {}
for _, n in names do S[n] = require("src/server/Services/" .. n) end
for _, n in names do S[n].Init() end
for _, n in names do S[n].Start() end

local rs = game:GetService("ReplicatedStorage")
local remotes = rs:FindFirstChild("BobaRemotes")
local lastState, fx = nil, {}
rawset(remotes:FindFirstChild("State"), "FireClient", function(_, _, payload) lastState = payload end)
rawset(remotes:FindFirstChild("Fx"), "FireClient", function(_, _, kind, payload) table.insert(fx, { kind = kind, p = payload }) end)
local Act = remotes:FindFirstChild("Act").OnServerInvoke
local Shop = remotes:FindFirstChild("Shop").OnServerInvoke

local function makePlayer(id, name)
	local p = Instance.new("Player")
	Mock.setInternal(p, "UserId", id)
	Mock.setInternal(p, "DisplayName", name)
	p.Parent = game:GetService("Players")
	local char = Instance.new("Model")
	local hrp = Instance.new("Part", char); hrp.Name = "HumanoidRootPart"
	local hand = Instance.new("Part", char); hand.Name = "RightHand"
	p.Character = char
	return p, hrp
end

local ana, anaHrp = makePlayer(101, "Ana")
local ben, benHrp = makePlayer(102, "Ben")

os.clock = Mock.clock -- services measure minigame time and rate limits with os.clock
local function advance(sec) Mock.runFor(sec) end

check("players join, data loads (memory mode), each claims a different shop", function()
	game:GetService("Players").PlayerAdded:Fire(ana)
	assert(lastState and lastState.plotId, "Ana got state + plot")
	assert(lastState.memoryOnly == true, "memory mode flagged in Studio without API access")
	local anaPlot = lastState.plotId
	game:GetService("Players").PlayerAdded:Fire(ben)
	assert(lastState.plotId ~= anaPlot, "Ben has a different plot")
	advance(25) -- customers spawn and walk to the counters
end)

local plotA = S.WorldService.get(ana)
local plotB = S.WorldService.get(ben)
local function at(hrp, plot, station)
	hrp.CFrame = plot.stations[station].CFrame
	advance(1.5) -- walking between stations takes a moment
end

check("first customer arrived with the tutorial order (Classic Milk Tea)", function()
	local sess = S.OrderService.getSession(ana)
	assert(sess.order, "Ana has an order")
	assert(sess.order.recipeId == "classic_milk_tea", "tutorial order")
	assert(S.CustomerService.isWaitingAtCounter(ana), "customer waiting at counter")
end)

check("cannot use stations from far away or in someone else's shop", function()
	at(anaHrp, plotB, "Brewer") -- Ana walks into Ben's shop
	local ok, err = Act(ana, "cup", "cup_regular")
	assert(ok == false and err == "too_far", "got " .. tostring(err))
	at(anaHrp, plotA, "Counter")
	ok, err = Act(ana, "cup", "cup_regular")
	assert(ok == false and err == "too_far", "counter is far from brewer")
end)

check("rejects malformed arguments", function()
	at(anaHrp, plotA, "Brewer")
	assert(select(2, Act(ana, 42)) == "bad_request")
	assert(select(2, Act(ana, "cup", {})) == "bad_arg")
	assert(select(2, Act(ana, "cup", string.rep("x", 100))) == "bad_arg")
	assert(select(2, Act(ana, "giveCoins", 1)) == "unknown_action")
end)


check("full drink at each station, held cup appears, serve pays + XP", function()
	at(anaHrp, plotA, "Brewer")
	assert(Act(ana, "cup", "cup_regular"))
	assert(ana.Character:FindFirstChild("HeldCup"), "held cup welded to hand")
	assert(Act(ana, "brewStart", "black_tea"))
	assert(select(2, Act(ana, "brewFinish", 1)) == "too_fast", "min brew time enforced")
	advance(2)
	assert(Act(ana, "brewFinish", 0.95))
	at(anaHrp, plotA, "Mixins"); assert(Act(ana, "addin", "milk"))
	at(anaHrp, plotA, "Toppings"); assert(Act(ana, "topping", "tapioca"))
	at(anaHrp, plotA, "IceSugar")
	assert(Act(ana, "ice", lastState.order.ice)); assert(Act(ana, "sweet", lastState.order.sweet))
	at(anaHrp, plotA, "ShakeSeal")
	assert(Act(ana, "shakeStart")); advance(2); assert(Act(ana, "shakeFinish", 0.9)); assert(Act(ana, "seal"))
	assert(lastState.drink.sealed)
	at(anaHrp, plotA, "Counter")
	local ok, err = Act(ana, "serve")
	assert(ok, "serve failed: " .. tostring(err))
	local served = fx[#fx]
	assert(served.kind == "served" and served.p.accepted and served.p.stars == 3, "3-star serve")
	assert(lastState.coins == served.p.coins and lastState.coins > 0, "coins credited")
	assert(lastState.xp == 20, "xp credited")
	assert(lastState.tutorial.step == 2, "tutorial advanced to the menu intro")
	-- Journal: the first guest was met (portrait toast) and now has one successful order.
	local met, servedN = 0, 0
	for _, e in lastState.journal do met += e.met; servedN += e.served end
	assert(met == 1 and servedN == 1, "journal met/served " .. met .. "/" .. servedN)
	local newFace = false
	for _, f in fx do if f.kind == "journal" and f.p.level == 1 then newFace = true end end
	assert(newFace, "new-guest journal toast")
	assert(not ana.Character:FindFirstChild("HeldCup"), "cup handed over")
	assert(not S.CustomerService.isWaitingAtCounter(ana), "served customer stepped away")
	advance(40) -- customer sits, sips, leaves; next customer arrives
	assert(S.CustomerService.isWaitingAtCounter(ana), "next customer arrived and ordered")
	assert(lastState.order and lastState.order.id == 2, "second order")
end)

check("spamming serve after serving pays nothing", function()
	local coins = lastState.coins
	for _ = 1, 5 do Act(ana, "serve") end
	assert(lastState.coins == coins, "no extra coins")
end)

check("shop purchases validate coins/level and update the shop", function()
	local ok, err = Shop(ana, "upgrade", "pro_kettle")
	assert(not ok and err == "level")
	ok = Shop(ana, "upgrade", "tip_jar")
	-- ~43 coins after first 3-star drink with bonus: not enough for the 80-coin tip jar yet
	assert(ok == false, "tip jar should be unaffordable after one drink")
	assert(select(2, Shop(ana, "hack", "tip_jar")) == "bad_request")
end)

check("theme + expansion through the Shop remote; tier 2 lets two customers line up", function()
	local data = S.PlayerDataService.get(ana)
	data.coins = 2000
	data.xp = 400 -- level 4
	advance(5)
	assert(Shop(ana, "theme", "strawberry_cafe"))
	assert(lastState.theme == "strawberry_cafe" and lastState.coins == 1750, "theme bought")
	advance(5)
	assert(Shop(ana, "expand", "next"))
	assert(lastState.shopTier == 2, "expanded")
	assert(plotA.cosmetics.tier2.Parent == plotA.model, "patio built")
	advance(30) -- with tier 2, a second customer comes and queues behind the first
	assert(S.CustomerService.lineLength(ana) == 2, "two customers in line, got " .. S.CustomerService.lineLength(ana))
end)

check("customers wait patiently, then leave politely with no penalty; line moves up", function()
	local coins = lastState.coins
	local firstOrder = lastState.order and lastState.order.id
	advance(300) -- beyond normal patience (240s)
	assert(lastState.coins == coins, "no coin penalty")
	assert(lastState.order == nil or lastState.order.id ~= firstOrder, "impatient customer left; next one stepped up")
end)

check("tutorial finish + settings are validated and stored", function()
	local tut = remotes:FindFirstChild("Tutorial")
	tut.OnServerEvent:Fire(ana, "finish")
	assert(lastState.tutorial.done == true)
	local set = remotes:FindFirstChild("Settings")
	set.OnServerEvent:Fire(ana, { music = 5, sfx = 0 / 0, reducedMotion = true })
	local data = S.PlayerDataService.get(ana)
	assert(data.settings.music == 1 and data.settings.sfx == 0.8 and data.settings.reducedMotion == true)
end)

check("rate limiter throttles a remote spam burst", function()
	local throttled = 0
	for _ = 1, 40 do
		local _, err = Act(ana, "ice", "regular")
		if err == "slow_down" then throttled += 1 end
	end
	assert(throttled > 0, "expected throttling")
end)

check("Studio test tools: coins, level up, wipe save (keeps the session lock)", function()
	local dev = remotes:FindFirstChild("Dev")
	assert(dev, "Dev remote exists in Studio")
	local Dev = dev.OnServerInvoke
	local data = S.PlayerDataService.get(ben)
	local before = data.coins
	assert(Dev(ben, "coins") == true and data.coins == before + 1000)
	assert(lastState.coins == data.coins, "state pushed to the client")
	local lv = lastState.level
	assert(Dev(ben, "levelUp") == true and lastState.level == lv + 1, "level went up")
	data.__lock = { jobId = "job", time = 1 }
	Shop(ben, "theme", "strawberry_cafe")
	assert(Dev(ben, "reset") == true)
	assert(data.coins == 0 and data.xp == 0 and data.cosmetics.equipped.theme == "classic", "data wiped in place")
	assert(data.__lock and data.__lock.jobId == "job", "lock kept so saving still works")
	assert(S.OrderService.getSession(ben).data == data, "session still points at the same data")
	assert(select(1, Dev(ben, "explode")) == false and select(1, Dev(ben, 42)) == false)
end)

check("Recipe Lab: tests the drink in hand at the shaker bench, discovers a secret once, keeps the drink", function()
	local sess = S.OrderService.getSession(ana)
	local data = S.PlayerDataService.get(ana)
	advance(2)
	at(anaHrp, plotA, "Brewer")
	assert(select(2, Act(ana, "lab")) == "too_far", "lab is on the shaker bench")
	at(anaHrp, plotA, "ShakeSeal")
	data.xp = math.max(data.xp, require("src/shared/Config/Economy").LevelXp[1])
	sess.drink = { cup = "cup_regular", addins = { "milk", "strawberry" }, toppings = { "cream_foam" }, shaken = false, sealed = false }
	data.recipes.strawberry_cloud = nil
	local coins = data.coins
	fx = {}
	assert(Act(ana, "lab"))
	local labFx, disc
	for _, f in fx do if f.kind == "lab" then labFx = f.p elseif f.kind == "discovered" then disc = f.p end end
	assert(labFx and labFx.kind == "secret" and disc and disc.recipeId == "strawberry_cloud", "secret discovered via the lab")
	assert(data.coins == coins + 60 and data.recipes.strawberry_cloud.discovered)
	assert(#sess.drink.addins == 2 and sess.drink.toppings[1] == "cream_foam", "drink untouched")
	fx = {}
	assert(Act(ana, "lab"))
	assert(data.coins == coins + 60, "no second reward")
	for _, f in fx do assert(f.kind ~= "discovered", "no second discovery") end
	sess.drink = { cup = "cup_regular", addins = {}, toppings = {}, shaken = false, sealed = false }
end)

check("café decorating: buy, place, move, store, finishes, filtered name — only in your own shop", function()
	local Decor = remotes:FindFirstChild("Decor").OnServerInvoke
	local data = S.PlayerDataService.get(ana)
	advance(2) -- rate limiter refills
	-- starter pieces are in storage; place the fern in a clear yard corner
	assert(data.furniture.owned.potted_fern == 1, "starter fern")
	local ok, err = Decor(ana, "place", "potted_fern", 15, 27, 0)
	assert(ok, err)
	local folder = plotA.model:FindFirstChild("Furniture")
	assert(folder and #folder:GetChildren() == 1, "fern built in Ana's shop")
	assert(#plotB.model:FindFirstChild("Furniture"):GetChildren() == 0, "nothing in Ben's shop")
	assert(lastState.furniture.placed[1].id == "potted_fern", "state carries placements")
	assert(select(2, Decor(ana, "place", "potted_fern", 17, 27, 0)) == "none_in_storage")
	assert(select(2, Decor(ana, "place", "chair_oak", 1, 27, 0)) == "path", "never on the queue line")
	assert(select(2, Decor(ana, "place", "chair_oak", 13, 17, 0)) == "blocked", "never on a seat")
	assert(select(2, Decor(ana, "place", "chair_oak", 15, 27, 0)) == "overlap")
	assert(select(2, Decor(ana, "place", "chair_oak", 1, 1, 0)) == "zone", "never in the work area")
	assert(select(2, Decor(ana, "place", "chair_oak", {}, 27, 0)) == "bad_request")
	-- buying
	advance(2)
	data.coins = 100
	assert(select(2, Decor(ana, "buy", "giant_boba")) == "locked", "level-gated")
	ok, err = Decor(ana, "buy", "table_round_oak")
	assert(ok and data.coins == 40 and data.furniture.owned.table_round_oak == 1, tostring(err))
	assert(select(2, Decor(ana, "buy", "table_round_oak")) == "not_enough_coins")
	-- move + rotate, then store back
	advance(2)
	assert(Decor(ana, "place", "table_round_oak", -12, 28, 0))
	ok, err = Decor(ana, "move", 2, -14, 28, 1)
	assert(ok and data.furniture.placed[2].x == -14 and data.furniture.placed[2].r == 1, tostring(err))
	assert(select(2, Decor(ana, "move", 2, 0, 28, 0)) == "path")
	assert(Decor(ana, "store", 2))
	assert(#data.furniture.placed == 1 and #plotA.model:FindFirstChild("Furniture"):GetChildren() == 1, "stored")
	assert(select(2, Decor(ana, "store", 9)) == "bad_request")
	-- finishes recolour the floor / dress the barista
	advance(2)
	assert(Decor(ana, "finish", "floor", "pink_tile"))
	assert(plotA.model.Floor.Material.Name == "Marble", "floor finish applied")
	assert(Decor(ana, "finish", "floor", "theme"))
	assert(plotA.model.Floor.Material.Name == "WoodPlanks", "back to the theme floor")
	assert(select(2, Decor(ana, "finish", "floor", "lava")) == "bad_request")
	-- 0.7.1 outside paint: awning/trim and roof colours, seen by everyone
	assert(Decor(ana, "finish", "accent", "sky"))
	local painted, roofed = 0, 0
	for _, d in plotA.model:GetDescendants() do
		if d:GetAttribute("ThemeRole") == "accent" and math.abs(d.Color.R * 255 - 0x8E) < 1.5 and math.abs(d.Color.B * 255 - 0xE8) < 1.5 then painted += 1 end
	end
	assert(Decor(ana, "finish", "roof", "rose"))
	for _, d in plotA.model:GetDescendants() do
		if d:GetAttribute("ThemeRole") == "roof" and d.Material.Name == "Slate" then roofed += 1 end
	end
	assert(painted >= 3 and roofed >= 1, "outside paint applied " .. painted .. "/" .. roofed)
	assert(lastState.cozy and lastState.cozy.score >= 4, "own paint counts toward the Cozy rating")
	local torso = Instance.new("Part", ana.Character); torso.Name = "UpperTorso"
	assert(Decor(ana, "finish", "apron", "matcha"))
	assert(ana.Character:FindFirstChild("BobaApron"), "apron on the barista")
	-- café name: cleaned, Roblox-filtered, shown on the sign; filtered or unavailable → refused
	advance(2)
	ok, err = Decor(ana, "name", "  Mochi  Moon ")
	assert(ok and data.cafeName == "Mochi Moon" and plotA.sign.Text == "Mochi Moon", tostring(err))
	assert(plotA.model:GetAttribute("CafeName") == "Mochi Moon")
	assert(select(2, Decor(ana, "name", "Other")) == "rename_cooldown")
	advance(31)
	assert(select(2, Decor(ana, "name", "Badword Tea")) == "name_filtered")
	assert(select(2, Decor(ana, "name", "<script>")) == "name_chars")
	Mock.filterDown = true
	assert(select(2, Decor(ana, "name", "Sunny Sips")) == "filter_unavailable", "never shows unfiltered text")
	Mock.filterDown = false
	assert(plotA.sign.Text == "Mochi Moon", "sign unchanged by refused names")
	-- spam is rate limited
	local limited = false
	for _ = 1, 20 do if select(2, Decor(ana, "finish", "wall", "sage")) == "slow_down" then limited = true end end
	assert(limited, "decor remote is rate limited")
end)

check("day/night + rain: lighting, lamp boost and workspace attributes follow the schedule", function()
	local A = S.AtmosphereService
	local Atm = require("src/shared/Config/Atmosphere")
	local Lighting = game:GetService("Lighting")
	local lamp
	for _, d in workspace:GetDescendants() do
		if d.ClassName == "PointLight" and d:GetAttribute("Lamp") then lamp = d break end
	end
	assert(lamp, "lamps are tagged with their day brightness")
	local base = lamp:GetAttribute("Lamp")
	A.forceRain = 0
	A.forceClock = 13
	A.step(0)
	assert(Lighting.ClockTime == 13 and workspace:GetAttribute("Night") == false and workspace:GetAttribute("Rain") == 0)
	assert(math.abs(lamp.Brightness - base) < 1e-6, "daytime lamps at their normal brightness")
	A.forceClock = 22
	A.forceRain = 1
	A.step(0)
	assert(workspace:GetAttribute("Night") == true and workspace:GetAttribute("Rain") == 1)
	assert(math.abs(lamp.Brightness - base * Atm.Night.LampBoost) < 1e-6, "lamps glow brighter at night")
	assert(Lighting.Brightness < Atm.Day.Brightness, "night/rain is dimmer")
	local win
	for _, d in plotA.model:GetDescendants() do if d:GetAttribute("NightGlow") then win = d break end end
	assert(win and win.Material.Name == "Neon", "café windows glow at night")
	-- Studio toggles go through the Dev remote
	local dev = remotes:FindFirstChild("Dev").OnServerInvoke
	local ok, msg = dev(ana, "rain")
	assert(ok and msg == "Rain off" and A.forceRain == 0, msg)
	ok, msg = dev(ana, "night")
	assert(ok and msg == "Day" and A.forceClock == 13, msg)
	A.forceRain, A.forceClock = nil, nil
	A.step(0)
	assert(win.Material.Name == "Glass", "windows back to glass by day")
	assert(workspace:GetAttribute("Clock") == 7, "schedule resumes: t=0 is 07:00")
end)

check("staff: hire gates, cashier/server/junior NPCs, tier 3, helper only while you play, seat tips", function()
	local Economy = require("src/shared/Config/Economy")
	local Employees = require("src/shared/Config/Employees")
	local data = S.PlayerDataService.get(ana)
	local sess = S.OrderService.getSession(ana)
	data.coins = 6000
	data.xp = Economy.LevelXp[5] -- level 6
	data.shopTier = 1
	S.OrderService.refresh(ana)
	advance(4)
	assert(select(2, Shop(ana, "hire", "cashier")) == "tier", "staff need the tier-2 shop")
	assert(select(2, Shop(ana, "hire", "boss")) == "unknown")
	assert(Shop(ana, "expand", "next"))
	assert(Shop(ana, "hire", "cashier"))
	assert(lastState.employees.cashier == true and lastState.coins == 6000 - Economy.ShopTiers[2].cost - 180, "cashier hired + charged")
	local staffFolder = plotA.model:FindFirstChild("Staff")
	assert(staffFolder and staffFolder:FindFirstChild("Staff_cashier"), "cashier NPC at the register")
	assert(sess:perk("patience") >= 45, "cashier patience perk")
	advance(4) -- shop rate limiter: 5 calls, then 1.5/s
	assert(select(2, Shop(ana, "hire", "cashier")) == "owned")
	assert(select(2, Shop(ana, "hire", "junior_barista")) == "tier", "junior barista needs the café")
	assert(Shop(ana, "hire", "server"))
	assert(Shop(ana, "expand", "next"))
	assert(lastState.shopTier == 3 and plotA.cosmetics.tier3.Parent == plotA.model, "Boba Café built")
	assert(Shop(ana, "hire", "junior_barista"))
	assert(staffFolder:FindFirstChild("Staff_server") and staffFolder:FindFirstChild("Staff_junior_barista"), "all three on shift")
	local apron = staffFolder.Staff_junior_barista:FindFirstChild("Apron")
	local tag
	for _, d in apron:GetDescendants() do if d.Name == "NameTag" then tag = d end end
	assert(tag and tag.Text == "Bao", "name on the apron")

	-- Hiring counts as activity, but Bao only helps while the owner is IN their café.
	anaHrp.CFrame = CFrame.new(0, 3, 0) -- out on the plaza
	advance(130)
	assert(S.CustomerService.lineLength(ana) >= 2, "line has a second guest, got " .. S.CustomerService.lineLength(ana))
	assert((data.stats.helped or 0) == 0, "no helping while the owner is away from the café")
	assert(not S.EmployeeService.ownerWorking(ana))
	-- Back in the café but idle past the 120 s window: still no help.
	at(anaHrp, plotA, "Counter")
	advance(30)
	assert((data.stats.helped or 0) == 0, "no helping while the owner is idle")
	-- Owner gets busy: one cup action counts as activity.
	at(anaHrp, plotA, "Brewer")
	Act(ana, "trash")
	assert(Act(ana, "cup", "cup_regular"))
	local coins, xp = data.coins, data.xp
	advance(45)
	assert(data.stats.helped == 1, "Junior Barista served one guest, got " .. tostring(data.stats.helped))
	local helped
	for _, f in fx do if f.kind == "staff" and f.p.kind == "helped" then helped = f.p end end
	assert(helped and helped.coins >= 1, "helped fx")
	local recipe = require("src/shared/Config/Recipes").ById[helped.recipeId]
	assert(recipe.tier == "starter", "starter recipe only")
	assert(data.xp == xp, "no XP from helper drinks")
	local jServed = 0
	for _, e in data.journal do jServed += e.served end
	assert(jServed == data.stats.served + data.stats.helped, "Bao's guests count in the journal: " .. jServed)
	assert(data.coins >= coins + helped.coins, "helper coins paid")
	-- The helped guest sits down, sips, and Theo collects the seat tip, walking only on the staff lane
	-- and seat paths (which furniture can never cover), then returns to his post.
	local L = require("src/shared/Config/CafeLayout")
	local R = require("src/shared/Logic/StaffRoute")
	local theo = staffFolder:FindFirstChild("Staff_server")
	local worst, farthest = 0, 0
	for _ = 1, 60 do
		advance(0.5)
		local root = theo:FindFirstChild("Root")
		local p = plotA.origin:PointToObjectSpace(root.Position)
		local best = math.huge
		for _, seg in L.Paths do
			best = math.min(best, R.distToSegment({ p.X, p.Z }, { seg[1], seg[2] }, { seg[3], seg[4] }))
		end
		worst = math.max(worst, best)
		farthest = math.max(farthest, math.sqrt((p.X + 5) ^ 2 + (p.Z - 12.8) ^ 2))
	end
	assert(farthest > 5, "Theo actually walked out to a table (" .. farthest .. ")")
	assert(worst <= 1.0, "Theo left the furniture-free lanes by " .. worst .. " studs")
	local tip
	for _, f in fx do if f.kind == "staff" and f.p.kind == "seatTip" then tip = f.p end end
	assert(tip and tip.coins == 2, "server seat tip")
	assert(data.stats.seatTips >= 2)
	-- Past the activity window (120 s) plus a drink in progress, Bao stops starting new drinks.
	advance(110)
	local n = data.stats.helped
	advance(90)
	assert(data.stats.helped == n, "idle owner: no new helper drinks (" .. n .. " -> " .. data.stats.helped .. ")")
	assert(staffFolder:FindFirstChild("Staff_junior_barista"), "Bao still on shift")
	local postP = plotA.origin:PointToObjectSpace(theo.Root.Position)
	assert(math.abs(postP.X + 5) < 1 and math.abs(postP.Z - 12.8) < 1, "Theo back at his post")
	assert((data.staffWork.server or 0) >= 1 and (data.staffWork.junior_barista or 0) >= 1, "staff work counted")
	-- Watchdog: drag Theo away mid-shift; he's back at his post within a few seconds.
	theo.Root.CFrame = plotA.origin * CFrame.new(30, 3, 60)
	advance(3)
	local back = plotA.origin:PointToObjectSpace(theo.Root.Position)
	assert(math.abs(back.X + 5) < 1 and math.abs(back.Z - 12.8) < 1, "stray staff returns to post")
end)

check("journal: Regulars greet with their lines and pay a loyalty tip; rewards are granted once and saved", function()
	local data = S.PlayerDataService.get(ana)
	-- Make every guest a Regular one serve away from Best Friends.
	local Customers = require("src/shared/Config/Customers")
	local J = require("src/shared/Config/Journal")
	local need = J.Levels[4].served
	for _, c in Customers do
		data.journal[c.id] = { met = need - 1, served = need - 1, level = 3 }
	end
	local coins0 = data.coins
	local defs = 0
	-- Serve the next guest by hand.
	advance(40)
	local def = S.CustomerService.frontDef(ana)
	assert(def, "a guest is at the counter")
	defs += 1
	at(anaHrp, plotA, "Brewer"); Act(ana, "trash")
	local order = S.OrderService.getSession(ana).order
	local r = require("src/shared/Config/Recipes").ById[order.recipeId]
	local s = S.OrderService.getSession(ana)
	local t = Mock.clock()
	assert(s:act("cup", order.cup or "cup_regular", t))
	if r.tea then assert(s:act("brewStart", r.tea, t)); assert(s:act("brewFinish", 0.95, t + 3)) end
	for _, a in r.addins do assert(s:act("addin", a, t + 3)) end
	for _, tp in r.toppings do assert(s:act("topping", tp, t + 3)) end
	s:act("ice", order.ice, t + 3); s:act("sweet", order.sweet, t + 3)
	assert(s:act("shakeStart", nil, t + 4)); assert(s:act("shakeFinish", 0.9, t + 6)); assert(s:act("seal", nil, t + 7))
	advance(8)
	at(anaHrp, plotA, "Counter")
	local before = #fx
	local ok, err = Act(ana, "serve")
	assert(ok, "serve: " .. tostring(err))
	local served, up
	for i = before + 1, #fx do
		if fx[i].kind == "served" then served = fx[i].p end
		if fx[i].kind == "journal" then up = fx[i].p end
	end
	assert(served and served.accepted, "accepted")
	assert(up and up.level == 4 and up.title == def.title and up.customerId == def.id, "Best Friends reward")
	assert(data.titles[def.title] and data.photos[def.id], "title + photo saved")
	assert(data.journal[def.id].level == 4 and data.journal[def.id].served == need, "journal saved")
	assert(lastState.journal[def.id].level == 4, "pushed to the client")
	if served.stars >= 2 then assert(served.tip >= 2, "loyalty tip") end
	assert(data.coins >= coins0 + J.Levels[4].coins, "best friends coins")
	-- Duplicate protection: re-serving pays nothing and grants nothing.
	local c1 = data.coins
	for _ = 1, 3 do Act(ana, "serve") end
	assert(data.coins == c1, "no duplicate rewards")
	assert(defs == 1)
end)

check("rush hour: starts on active play only, busier line + bonus coins, clear end summary, mods cleared", function()
	local Events = require("src/shared/Config/Events")
	local st = S.EventService.state(ana)
	assert(st, "event clock for Ana")
	for _ = 1, 200 do if not st.active then break end advance(1) end
	-- Away from the café: the clock does not move.
	anaHrp.CFrame = CFrame.new(0, 3, 0)
	local played = st.played
	advance(200)
	assert(st.played == played, "no event time while away")
	assert(not st.active)
	-- Busy in the café: counts, and an event starts when due.
	at(anaHrp, plotA, "Brewer"); Act(ana, "trash"); assert(Act(ana, "cup", "cup_regular"))
	st.nextAt = st.played + 3
	local before = #fx
	advance(5)
	assert(st.active == "rush_hour", "rush started after active play")
	local start
	for i = before + 1, #fx do if fx[i].kind == "event" and fx[i].p.kind == "start" then start = fx[i].p end end
	assert(start and start.view.left > 100 and start.view.coinBonus > 0, "start fx with countdown + bonus")
	assert(lastState.event and lastState.event.id == "rush_hour", "state carries the event")
	assert((S.OrderService.mods(ana).coinBonus or 0) > 0, "coin bonus active")
	-- Serve during the rush: the bonus shows on the result.
	for _ = 1, 30 do if S.CustomerService.isWaitingAtCounter(ana) then break end advance(1) end
	assert(S.CustomerService.isWaitingAtCounter(ana), "guest at the counter")
	at(anaHrp, plotA, "Brewer"); Act(ana, "trash")
	local s = S.OrderService.getSession(ana)
	local order = s.order
	local r = require("src/shared/Config/Recipes").ById[order.recipeId]
	local t = Mock.clock()
	assert(s:act("cup", order.cup or "cup_regular", t))
	if r.tea then assert(s:act("brewStart", r.tea, t)); assert(s:act("brewFinish", 0.95, t + 3)) end
	for _, a in r.addins do assert(s:act("addin", a, t + 3)) end
	for _, tp in r.toppings do assert(s:act("topping", tp, t + 3)) end
	s:act("ice", order.ice, t + 3); s:act("sweet", order.sweet, t + 3)
	assert(s:act("shakeStart", nil, t + 4)); assert(s:act("shakeFinish", 0.9, t + 6)); assert(s:act("seal", nil, t + 7))
	advance(8)
	at(anaHrp, plotA, "Counter")
	before = #fx
	assert(Act(ana, "serve"))
	local served
	for i = before + 1, #fx do if fx[i].kind == "served" then served = fx[i].p end end
	assert(served.accepted and (served.eventCoins or 0) > 0, "rush bonus on the serve: " .. tostring(served.eventCoins))
	assert(st.served == 1 and st.bonus == served.eventCoins, "counted for the summary")
	-- It ends on time even if the owner goes idle; summary + mods cleared.
	before = #fx
	advance(Events.List[1].duration + 2)
	local ended
	for i = before + 1, #fx do if fx[i].kind == "event" and fx[i].p.kind == "end" then ended = fx[i].p end end
	assert(ended and ended.summary.served == 1, "end summary")
	assert(lastState.event == nil, "state cleared")
	assert(next(S.OrderService.mods(ana)) == nil, "mods cleared")
	assert(S.PlayerDataService.get(ana).stats.rushes >= 1, "rush counted in stats")
	assert(not S.EventService.startNow(ana, "nope"), "unknown event refused")
end)

check("Cozy rating (0.7.1): decorating levels up the café, pays a tip, makes guests patient; plaza ranks it", function()
	local Decor = remotes:FindFirstChild("Decor").OnServerInvoke
	local data = S.PlayerDataService.get(ana)
	data.coins += 2000
	data.xp = math.max(data.xp, 5000)
	fx = {}
	local before = lastState.cozy
	assert(before, "state has cozy")
	local placed = 0
	for _, id in { "table_round_oak", "chair_oak", "garden_lantern", "bamboo_pot", "cushion_sakura", "paper_lantern" } do
		advance(1)
		assert(Decor(ana, "buy", id))
		local done = false
		local FL = require("src/shared/Logic/FurnitureLogic")
		local F = require("src/shared/Config/Furniture")
		for x = -20, 20, 2 do
			for z = 12, 30, 2 do
				if not done then
					local sx, sz = FL.snap(F, F.ById[id], 0, x, z)
					local ok, err = Decor(ana, "place", id, sx, sz, 0)
					if err == "slow_down" then
						advance(4)
						ok = Decor(ana, "place", id, sx, sz, 0)
					end
					if ok then placed += 1; done = true end
				end
			end
		end
	end
	if placed < 4 then
		local errs = {}
		for _, id in { "chair_oak", "garden_lantern" } do
			local _, e1 = Decor(ana, "place", id, -14, 28, 0)
			advance(4)
			table.insert(errs, id .. "=" .. tostring(e1) .. " owned=" .. tostring(data.furniture.owned[id]) .. " placed=" .. #data.furniture.placed)
		end
		error("placed " .. placed .. " " .. table.concat(errs, " "))
	end
	local cozy = lastState.cozy
	assert(cozy.score > before.score and cozy.level >= 1, "level " .. cozy.level .. " score " .. cozy.score)
	local up = nil
	for _, f in fx do if f.kind == "cozy" and f.p.up then up = f.p end end
	assert(up and up.tip >= 1, "cozy level-up fx")
	-- The tip shows up in the reward, through the real reward path.
	local s = S.OrderService.getSession(ana)
	local mods = S.OrderService.cozyFor(ana)
	assert(mods.tip == cozy.tip)
	-- Guests say something about the café sometimes.
	local seen = false
	for _ = 1, 40 do
		local line = S.CustomerService.remarkFor(ana)
		if line then seen = true break end
	end
	assert(seen, "a remark in 40 tries")
	S.PlazaService.refresh()
	local text = S.WorldService.leaderboardRows.Text
	assert(text:find("Coziest Cafés", 1, true) and text:find(ana.DisplayName .. " · " .. cozy.icon, 1, true), text)
	assert(s ~= nil)
end)

check("menu choice + cup designs (0.7.2): through the real remotes", function()
	local rawDecor = remotes:FindFirstChild("Decor").OnServerInvoke
	local function Decor(...)
		local ok, err = rawDecor(...)
		if err == "slow_down" then
			advance(4)
			ok, err = rawDecor(...)
		end
		return ok, err
	end
	local data = S.PlayerDataService.get(ana)
	local s = S.OrderService.getSession(ana)
	advance(5)
	-- Menu: take drinks off down to the minimum; the board and orders follow.
	local list = s:availableRecipes()
	assert(#list >= 4, "Ana knows " .. #list .. " drinks")
	for i = 1, #list - 3 do
		local ok, err = Shop(ana, "menuOff", list[i])
		if err == "slow_down" then advance(4); ok, err = Shop(ana, "menuOff", list[i]) end
		assert(ok, tostring(err))
	end
	advance(4)
	assert(select(2, Shop(ana, "menuOff", list[#list])) == "min", "minimum enforced")
	assert(lastState.menu.info.size == 3 and lastState.menu.off[list[1]] == true, "state carries the menu")
	assert(lastState.menu.info.focused == true, "3 of " .. #list .. " = Focused")
	for _ = 1, 30 do
		local o = s:newOrder(math.random, { list[1], list[1] })
		assert(not data.menu.off[o.recipeId], "ordered an off-menu drink " .. o.recipeId)
	end
	s:clearOrder()
	assert(select(2, Shop(ana, "menuOff", "not_a_drink")) == "unknown")
	advance(4)
	assert(Shop(ana, "menuOn", list[1]))
	assert(not data.menu.off[list[1]])
	-- Cups: gift-only and locked cups refused, buying equips, the held cup wears the sleeve.
	advance(2)
	data.coins += 1000
	assert(select(2, Decor(ana, "cupbuy", "royal_gold")) == "gift_only")
	assert(select(2, Decor(ana, "cup", "taro_stars")) == "not_owned")
	assert(select(2, Decor(ana, "cupbuy", "nope")) == "bad_request")
	local before = data.coins
	assert(Decor(ana, "cupbuy", "kraft"))
	assert(data.coins == before - 60 and data.cups.owned.kraft and data.cups.equipped == "kraft")
	assert(lastState.cups.equipped == "kraft", "state carries cups")
	assert(select(2, Decor(ana, "cupbuy", "kraft")) == "owned")
	advance(2)
	assert(S.OrderService.cupDesign(ana).id == "kraft")
	local CupBuilder = require("src/shared/CupBuilder")
	local cup = CupBuilder.build({ cup = "cup_regular", addins = {}, toppings = {} }, { design = S.OrderService.cupDesign(ana) })
	local sleeveParts = 0
	for _, d in cup:GetDescendants() do if d:GetAttribute("Kind") == "sleeve" then sleeveParts += 1 end end
	assert(sleeveParts >= 2 and sleeveParts <= 9, "sleeve parts " .. sleeveParts)
	assert(Decor(ana, "cup", "plain"))
	assert(data.cups.equipped == "plain" and S.OrderService.cupDesign(ana).id == "plain")
end)

check("plaza: leaderboard lists this server's baristas by drinks served", function()
	S.PlazaService.refresh()
	local text = S.WorldService.leaderboardRows.Text
	assert(text:find("🥇", 1, true) and text:find(ana.DisplayName, 1, true), "board: " .. text)
	local rows = S.PlazaService.rows({ { name = "B", served = 3 }, { name = "A", served = 9 }, { name = "C", served = 3 } })
	assert(rows:find("\n🥇 A · 9") and rows:find("🥈 B", 1, true) and rows:find("🥉 C", 1, true), rows)
	assert(S.PlazaService.rows({}):find("Serve drinks", 1, true))
	local both = S.PlazaService.rows({ { name = "B", served = 3, cozy = 50, cozyName = "🌷 Charming" }, { name = "A", served = 9, cozy = 12, cozyName = "☕ Cozy" } })
	assert(both:find("🛋 Coziest Cafés\n🥇 B · 🌷 Charming\n🥈 A · ☕ Cozy", 1, true), both)
	assert(S.PlazaService.rows({}):find("Decorate your café", 1, true))
end)

check("Studio test tool 'staff' makes a full Boba Café for Ben", function()
	local dev = remotes:FindFirstChild("Dev").OnServerInvoke
	local ok, msg = dev(ben, "staff")
	assert(ok, msg)
	local data = S.PlayerDataService.get(ben)
	assert(data.shopTier == 3 and data.employees.junior_barista and data.employees.cashier and data.employees.server)
	local folder = plotB.model:FindFirstChild("Staff")
	assert(folder and #folder:GetChildren() == 3, "three staff NPCs in Ben's shop")
end)

check("Studio test tools do not exist outside Studio", function()
	local RunService = game:GetService("RunService")
	remotes:FindFirstChild("Dev"):Destroy()
	rawset(RunService, "IsStudio", function() return false end)
	S.DevService.Start()
	rawset(RunService, "IsStudio", function() return true end)
	assert(remotes:FindFirstChild("Dev") == nil, "no Dev remote on a live server")
end)

check("player leaving frees the shop and customer", function()
	game:GetService("Players").PlayerRemoving:Fire(ana)
	assert(S.WorldService.get(ana) == nil)
	assert(plotA.model:GetAttribute("OwnerUserId") == 0)
	assert(#plotA.model:FindFirstChild("Furniture"):GetChildren() == 0, "furniture cleared for the next owner")
	assert(plotA.sign.Text == "Open Boba Shop")
	assert(plotA.model:FindFirstChild("Staff") == nil, "staff go home with the owner")
	assert(not S.CustomerService.isWaitingAtCounter(ana))
end)

advance(60)
for _, e in Mock.errors do failed += 1; print("FAIL (in thread) " .. e) end
print(string.format("\nAPI checks: %d · e2e: %d passed, %d failed", Mock.apiChecks, passed, failed))
if failed > 0 then error("e2e failed") end
