-- Headless BOT PLAYTEST: fresh bot players play long sessions through the real server code (remotes,
-- services, NPCs) on the API-validated Roblox mock, with virtual time. It looks for errors, stuck
-- customers/staff, instance leaks, money bugs and save problems, and prints each bot's timeline.
-- This is NOT a Studio playtest: nothing is rendered, and "fun" can't be measured here.
-- Usage: tools/luau-runner/target/release/luau-runner tools/bot_playtest.luau   (90 virtual minutes; run by scripts/test.sh)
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
local realPrint = print
local warnings = {}
warn = function(...)
	local t = {}
	for _, v in { ... } do table.insert(t, tostring(v)) end
	table.insert(warnings, table.concat(t, " "))
end
print = function() end

local MINUTES = 90
local Net = require("src/shared/Net")
Net.setupServer()
local names = { "PlayerDataService", "WorldService", "AtmosphereService", "BobaAnalytics", "CustomerService", "OrderService", "FurnitureService", "EmployeeService", "EventService", "PlazaService", "PurchaseService", "DevService" }
local S = {}
for _, n in names do S[n] = require("src/server/Services/" .. n) end
for _, n in names do S[n].Init() end
for _, n in names do S[n].Start() end
local Recipes = require("src/shared/Config/Recipes")
local Economy = require("src/shared/Config/Economy")
local Employees = require("src/shared/Config/Employees")
local Furniture = require("src/shared/Config/Furniture")
local Journal = require("src/shared/Config/Journal")
local DataSchema = require("src/shared/Logic/DataSchema")
local FurnitureLogic = require("src/shared/Logic/FurnitureLogic")

local rs = game:GetService("ReplicatedStorage")
local remotes = rs:FindFirstChild("BobaRemotes")
local state, fxLog = {}, {}
rawset(remotes:FindFirstChild("State"), "FireClient", function(_, p, payload) state[p] = payload end)
rawset(remotes:FindFirstChild("Fx"), "FireClient", function(_, p, kind, payload)
	fxLog[p] = fxLog[p] or {}
	table.insert(fxLog[p], { kind = kind, p = payload, t = Mock.clock() })
end)
local Act = remotes:FindFirstChild("Act").OnServerInvoke
local Shop = remotes:FindFirstChild("Shop").OnServerInvoke
local Decor = remotes:FindFirstChild("Decor").OnServerInvoke
local Tutorial = remotes:FindFirstChild("Tutorial")
os.clock = Mock.clock

local seed = 12345
local function rand()
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed / 2147483648
end

local profiles = {
	{ name = "Careful, saves for goals", miss = 0.03, q = 0.9, decorEvery = 240, saver = true },
	{ name = "Average, saves for goals", miss = 0.10, q = 0.75, decorEvery = 360, saver = true },
	{ name = "Speedy-sloppy, follows the goal bar", miss = 0.25, q = 0.6, decorEvery = 600, goalBar = true },
	{ name = "Wanderer", miss = 0.10, q = 0.75, decorEvery = 300, wanders = true },
}
local bots = {}
for i, prof in profiles do
	local p = Instance.new("Player")
	Mock.setInternal(p, "UserId", 200 + i)
	Mock.setInternal(p, "DisplayName", "Bot" .. i)
	p.Parent = game:GetService("Players")
	local char = Instance.new("Model")
	local hrp = Instance.new("Part", char); hrp.Name = "HumanoidRootPart"
	local hand = Instance.new("Part", char); hand.Name = "RightHand"
	p.Character = char
	game:GetService("Players").PlayerAdded:Fire(p)
	table.insert(bots, { p = p, hrp = hrp, prof = prof, plot = S.WorldService.get(p), m = {}, serves = 0, remakes = 0, refused = {}, lastOrderAt = 0, nextDecor = prof.decorEvery, awayUntil = 0, wanderAt = 900 })
end

local anomalies = {}
local function anomaly(msg)
	if #anomalies < 60 then table.insert(anomalies, string.format("[%5.1f min] %s", Mock.clock() / 60, msg)) end
end
local function advance(sec) Mock.runFor(sec) end
local function at(b, station)
	b.hrp.CFrame = b.plot.stations[station].CFrame
	advance(1.2)
end
local function mark(b, k)
	b.m[k] = b.m[k] or Mock.clock()
end
local function act(b, ...)
	local ok, err = Act(b.p, ...)
	if not ok and err ~= "slow_down" then
		b.refused[err or "?"] = (b.refused[err or "?"] or 0) + 1
	end
	return ok, err
end

local function makeDrink(b)
	local st = state[b.p]
	local order = st and st.order
	if not order or not S.CustomerService.isWaitingAtCounter(b.p) then return end
	local r = Recipes.ById[order.recipeId]
	if not r then anomaly(b.p.DisplayName .. ": order for unknown recipe " .. tostring(order.recipeId)); return end
	at(b, "Brewer")
	act(b, "trash")
	act(b, "cup", order.cup or "cup_regular")
	if r.tea then
		act(b, "brewStart", r.tea); advance(2.2); act(b, "brewFinish", b.prof.q + rand() * 0.1)
	end
	if #r.addins > 0 then
		at(b, "Mixins")
		for _, a in r.addins do act(b, "addin", a) end
	end
	if #r.toppings > 0 then
		at(b, "Toppings")
		for i, tp in r.toppings do
			if not (i == #r.toppings and rand() < b.prof.miss) then act(b, "topping", tp) end
		end
	end
	at(b, "IceSugar")
	act(b, "ice", order.ice); act(b, "sweet", order.sweet)
	at(b, "ShakeSeal")
	act(b, "shakeStart"); advance(2.2); act(b, "shakeFinish", b.prof.q); act(b, "seal")
	if rand() < 0.08 then act(b, "lab") end
	at(b, "Counter")
	local n = #(fxLog[b.p] or {})
	local ok, err = act(b, "serve")
	if ok then
		for i = n + 1, #fxLog[b.p] do
			local f = fxLog[b.p][i]
			if f.kind == "served" then
				if f.p.accepted then
					b.serves += 1
					mark(b, "firstDrink")
					b.lastOrderAt = Mock.clock()
				else
					b.remakes += 1
				end
			end
		end
	elseif err then
		anomaly(b.p.DisplayName .. ": serve refused: " .. err)
	end
	if not st.tutorial.done and b.serves >= 1 then Tutorial.OnServerEvent:Fire(b.p, "finish") end
end

-- One purchase attempt per turn: expansion, then a hire, then a recipe, then an upgrade, then a theme.
local function shop(b)
	local st = state[b.p]
	if not st then return end
	local data = S.PlayerDataService.get(b.p)
	local tries = {}
	local nextTier = Economy.ShopTiers[(data.shopTier or 1) + 1]
	if nextTier then table.insert(tries, { "expand", "next", nextTier.cost, "expand" .. ((data.shopTier or 1) + 1) }) end
	for _, e in Employees.List do
		if not data.employees[e.id] then table.insert(tries, { "hire", e.id, e.cost, "hire" }) end
	end
	for _, r in Recipes.List do
		if not r.hidden and not (data.recipes[r.id] and data.recipes[r.id].learned) and r.unlockCost > 0 then
			table.insert(tries, { "recipe", r.id, r.unlockCost, "recipe" })
		end
	end
	for _, u in Economy.Upgrades do
		if not data.upgrades[u.id] then table.insert(tries, { "upgrade", u.id, u.cost, "upgrade" }) end
	end
	table.sort(tries, function(a, c) return a[3] < c[3] end)
	-- Goal-bar follower: buys whatever the HUD goal bar points at (expansion once it's unlocked).
	if b.prof.goalBar then
		local nt = nextTier
		if nt and (state[b.p].level or 1) >= nt.unlockLevel then
			if data.coins >= nt.cost and Shop(b.p, "expand", "next") then mark(b, "first_expand" .. ((data.shopTier or 1))) end
			return
		end
	end
	-- Savers: buy one recipe early, then put the next expansion / hire first and buy nothing else until it's done.
	if b.prof.saver and (b.m.first_recipe or data.coins >= 200) then
		for _, t in tries do
			if (t[1] == "expand" or t[1] == "hire") then
				if data.coins >= t[3] then
					if Shop(b.p, t[1], t[2]) then mark(b, "first_" .. t[4]); mark(b, "firstPurchase") end
				end
				local lvlOk = t[1] ~= "hire" or (Employees.ById and true)
				if lvlOk then return end
			end
		end
	end
	for _, t in tries do
		if data.coins >= t[3] then
			local ok = Shop(b.p, t[1], t[2])
			if ok then
				mark(b, "first_" .. t[4])
				mark(b, "firstPurchase")
				return
			end
		end
	end
end

-- 0.7.2: Careful bot wears a cup design once it can afford one; Average bot keeps a Focused menu.
local function styleChoices(b)
	local data = S.PlayerDataService.get(b.p)
	if b.prof.name:find("Careful") and data.cups.equipped == "plain" and data.coins >= 200 then
		if Decor(b.p, "cupbuy", "kraft") then mark(b, "firstCup") end
	end
	if b.prof.name:find("Average") then
		local s = S.OrderService.getSession(b.p)
		local list = s:availableRecipes()
		for i = 1, #list - 4 do
			if not data.menu.off[list[i]] then
				Shop(b.p, "menuOff", list[i])
			end
		end
	end
end

local function decorate(b)
	local data = S.PlayerDataService.get(b.p)
	local options = {}
	for _, f in Furniture.List do
		if f.price <= data.coins * 0.5 and f.unlockLevel <= (state[b.p] and state[b.p].level or 1) then table.insert(options, f) end
	end
	if #options == 0 then return end
	local f = options[math.floor(rand() * #options) + 1]
	if not Decor(b.p, "buy", f.id) then return end
	for _ = 1, 25 do
		local r = math.floor(rand() * 4)
		local x, z = FurnitureLogic.snap(Furniture, f, r, rand() * 42 - 21, if rand() < 0.15 then rand() * 8 - 4 else 12 + rand() * 18)
		local ok = Decor(b.p, "place", f.id, x, z, r)
		if ok then
			mark(b, "firstDecor")
			b.placed = (b.placed or 0) + 1
			return
		end
	end
end

-- Monitors -------------------------------------------------------------------------------------
local baseline = nil
local function monitor()
	local count = #workspace:GetDescendants()
	baseline = baseline or count
	for _, b in bots do
		local data = S.PlayerDataService.get(b.p)
		if not data then anomaly(b.p.DisplayName .. ": data missing"); continue end
		if data.coins < 0 then anomaly(b.p.DisplayName .. ": negative coins " .. data.coins) end
		-- Customers in this plot (leak check).
		local npcs = 0
		for _, d in workspace:GetChildren() do
			if d.ClassName == "Model" and d.Name:sub(1, 9) == "Customer_" then
				local root = d:FindFirstChild("HumanoidRootPart") or d.PrimaryPart
				if root and (root.Position - b.plot.origin.Position).Magnitude < 45 then npcs += 1 end
			end
		end
		if npcs > 12 then anomaly(b.p.DisplayName .. ": " .. npcs .. " customer NPCs near the café (leak?)") end
		-- Customers keep coming while the owner plays.
		if not b.awayActive and Mock.clock() - b.lastOrderAt > 150 and b.serves > 0 then
			anomaly(string.format("%s: no accepted serve for %.0f s (line %d, waiting %s)", b.p.DisplayName, Mock.clock() - b.lastOrderAt,
				S.CustomerService.lineLength(b.p), tostring(S.CustomerService.isWaitingAtCounter(b.p))))
			b.lastOrderAt = Mock.clock()
		end
		-- Staff idle at their posts.
		local shopStaff = S.EmployeeService._shop(b.p)
		if shopStaff then
			for id, npc in shopStaff.npcs do
				local root = npc.root or (npc.model and npc.model.PrimaryPart)
				local post = npc.post
				if root and post and (shopStaff.busy[id] or 0) == 0 and (root.Position - (post * CFrame.new(0, 2.1, 0)).Position).Magnitude > 3 then
					anomaly(b.p.DisplayName .. ": idle " .. id .. " is away from their post")
				end
			end
		end
		-- Save round trip keeps the important fields.
		local copy = DataSchema.migrate(table.clone(data))
		DataSchema.sanitize(copy)
		if copy.coins ~= data.coins or copy.xp ~= data.xp then anomaly(b.p.DisplayName .. ": sanitize changed coins/xp") end
		for id, e in data.journal do
			if not copy.journal[id] or copy.journal[id].served ~= e.served then anomaly(b.p.DisplayName .. ": sanitize changed journal " .. id) end
		end
	end
	return count
end

-- Main loop ------------------------------------------------------------------------------------
local counts = {}
local function census()
	local byName = {}
	for _, d in workspace:GetDescendants() do
		local k = d.ClassName .. ":" .. d.Name
		if d.ClassName == "TextLabel" or d.ClassName == "SurfaceGui" then
			local a = d.Parent
			local path = {}
			for _ = 1, 4 do
				if a and a ~= workspace then table.insert(path, 1, a.Name); a = a.Parent end
			end
			k ..= " in " .. table.concat(path, "/")
		end
		byName[k] = (byName[k] or 0) + 1
	end
	return byName
end
local census0 = nil
local census60 = nil
advance(20)
census0 = census()
local nextMonitor = 0
while Mock.clock() < MINUTES * 60 do
	for _, b in bots do
		local now = Mock.clock()
		if b.prof.wanders and now >= b.wanderAt and not b.awayActive then
			b.awayActive = true
			b.awayUntil = now + 180
			b.helpedBefore = S.PlayerDataService.get(b.p).stats.helped or 0
			b.hrp.CFrame = CFrame.new(0, 3, 30) -- plaza
		end
		if b.awayActive then
			if now >= b.awayUntil then
				b.awayActive = false
				b.wanderAt = now + 900
				b.lastOrderAt = now
				local helped = (S.PlayerDataService.get(b.p).stats.helped or 0) - b.helpedBefore
				if helped > 1 then anomaly(b.p.DisplayName .. ": Bao made " .. helped .. " drinks while the owner was in the plaza") end
				b.wanders = (b.wanders or 0) + 1
			end
		else
			makeDrink(b)
			shop(b)
			if now >= b.nextDecor then
				styleChoices(b)
				decorate(b)
				b.nextDecor = now + b.prof.decorEvery
			end
		end
	end
	advance(1)
	if not census60 and Mock.clock() >= MINUTES * 60 * 0.67 then
		census60 = census()
	end
	if Mock.clock() >= nextMonitor then
		table.insert(counts, monitor())
		nextMonitor = Mock.clock() + 30
	end
end

-- Report ---------------------------------------------------------------------------------------
print = realPrint
local function mm(t) return if t then string.format("%5.1f", t / 60) else "    -" end
print(string.format("Bot playtest: %d bots, %d virtual minutes (headless mock, not Studio)\n", #bots, MINUTES))
for _, b in bots do
	local data = S.PlayerDataService.get(b.p)
	local st = state[b.p]
	local fxs = fxLog[b.p] or {}
	local rushes, journalUps, vip, helped = 0, 0, 0, data.stats.helped or 0
	for _, f in fxs do
		if f.kind == "event" and f.p.kind == "start" then rushes += 1; b.m.firstRush = b.m.firstRush or f.t end
		if f.kind == "journal" and f.p.level >= 2 then journalUps += 1 end
		if f.kind == "served" and f.p.vip then vip += 1 end
	end
	local met, regulars = 0, 0
	for _, e in data.journal do
		met += 1
		if e.level >= 3 then regulars += 1 end
	end
	print(string.format("== %s (%s): level %d, tier %d, coins %d, serves %d, remakes %d, helped by Bao %d",
		b.p.DisplayName, b.prof.name, st.level, data.shopTier, data.coins, b.serves, b.remakes, helped))
	print(string.format("   first drink %s · first purchase %s · first decor %s · first rush %s · tier2 %s · first hire %s · tier3 %s (min)",
		mm(b.m.firstDrink), mm(b.m.firstPurchase), mm(b.m.firstDecor), mm(b.m.firstRush), mm(b.m.first_expand2), mm(b.m.first_hire), mm(b.m.first_expand3)))
	local sess = S.OrderService.getSession(b.p)
	local mi = sess:menuInfo()
	print(string.format("   menu: %d of %d drinks%s · cup: %s", mi.size, mi.known, if mi.focused then " (Focused)" else "", data.cups.equipped))
	local cz = S.OrderService.cozyFor(b.p)
	print(string.format("   cozy: %s %s (%d pts, +%d tip, +%gs patience)", cz.icon, cz.name, cz.score, cz.tip, cz.patience))
	print(string.format("   journal: met %d/12, Regulars %d, level-ups %d · rushes %d · VIP serves %d · furniture placed %d · staff %s",
		met, regulars, journalUps, rushes, vip, b.placed or 0, (function()
			local t = {}
			for id in data.employees do table.insert(t, id) end
			table.sort(t)
			return #t > 0 and table.concat(t, ",") or "none"
		end)()))
	local ref = {}
	for k, v in b.refused do table.insert(ref, k .. "×" .. v) end
	table.sort(ref)
	print("   refused actions: " .. (if #ref > 0 then table.concat(ref, ", ") else "none"))
end
print(string.format("\nworkspace instances: start %d, end %d (max %d)", counts[1] or 0, counts[#counts] or 0, (function()
	local m = 0
	for _, c in counts do m = math.max(m, c) end
	return m
end)()))
do
	local c1, diffs = census(), {}
	for k, v in c1 do
		local d = v - (census0[k] or 0)
		if d >= 8 then table.insert(diffs, { k, d }) end
	end
	table.sort(diffs, function(a, b) return a[2] > b[2] end)
	local line = {}
	for i = 1, math.min(12, #diffs) do table.insert(line, diffs[i][1] .. " +" .. diffs[i][2]) end
	print("biggest instance growth: " .. table.concat(line, ", "))
	local late = {}
	for k, v in c1 do
		local d = v - ((census60 or {})[k] or 0)
		if d >= 4 then table.insert(late, k .. " +" .. d) end
	end
	table.sort(late)
	print("growth in the last third (should be furniture only): " .. (if #late > 0 then table.concat(late, ", ") else "none"))
	local tl = {}
	for i = 1, #counts, 20 do table.insert(tl, counts[i]) end
	print("instances every 10 min: " .. table.concat(tl, " "))
end
print(string.format("thread errors: %d, warnings: %d, anomalies: %d", #Mock.errors, #warnings, #anomalies))
for i, e in Mock.errors do if i <= 10 then print("ERROR " .. e) end end
for i, w in warnings do if i <= 10 then print("WARN  " .. w) end end
for _, a in anomalies do print("ANOMALY " .. a) end
print(string.format("bot playtest: %d errors, %d anomalies", #Mock.errors, #anomalies))
if #Mock.errors > 0 or #anomalies > 0 then
	error("bot playtest found problems")
end
