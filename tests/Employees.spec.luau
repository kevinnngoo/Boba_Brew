local T = require("tests/TestKit")
local ShopSession = require("src/shared/Logic/ShopSession")
local DataSchema = require("src/shared/Logic/DataSchema")
local EmployeeLogic = require("src/shared/Logic/EmployeeLogic")
local E = require("src/shared/Config/Employees")
local Economy = require("src/shared/Config/Economy")
local Recipes = require("src/shared/Config/Recipes")
local deps = T.deps()
local rand = function()
	return 0.5
end

local function levelData(level)
	local data = DataSchema.migrate(nil)
	data.xp = if level > 1 then Economy.LevelXp[level - 1] else 0
	return data
end

local function brewClassic(s, t)
	assert(s:act("cup", "cup_regular", t))
	assert(s:act("brewStart", "black_tea", t))
	assert(s:act("brewFinish", 0.9, t + 2))
	assert(s:act("addin", "milk", t + 3))
	assert(s:act("topping", "tapioca", t + 3))
	assert(s:act("shakeStart", nil, t + 4))
	assert(s:act("shakeFinish", 0.9, t + 6))
	assert(s:act("seal", nil, t + 7))
end

T.describe("Staff config", function()
	T.it("three roles, sane costs, gated by tier and level, no wages", function()
		T.eq(#E.List, 3)
		local ids = {}
		for _, e in E.List do
			ids[e.id] = true
			T.truthy(e.cost > 0 and e.cost <= 2000, e.id .. " cost")
			T.truthy(Economy.ShopTiers[e.tier] ~= nil, e.id .. " tier exists")
			T.truthy(e.unlockLevel >= Economy.ShopTiers[e.tier].unlockLevel, e.id .. " not before its tier")
			T.truthy(e.effect.wage == nil, e.id .. " has no wage")
			T.truthy(#e.npcName >= 2 and e.look.shirt and e.look.skin and e.look.hair, e.id .. " look")
		end
		T.truthy(ids.cashier and ids.server and ids.junior_barista, "roles")
	end)
	T.it("tier 3 exists, costs more than tier 2 and widens the queue", function()
		local t2, t3 = Economy.ShopTiers[2], Economy.ShopTiers[3]
		T.truthy(t3 and t3.cost > t2.cost and t3.queue == 3 and t3.unlockLevel > t2.unlockLevel)
	end)
	T.it("helper is clearly weaker than playing: starter drinks only, < half the coins of a 2-star serve", function()
		T.truthy(E.Helper.coinShare < 0.5 and E.Helper.workSeconds >= 20 and E.Helper.activeWindow <= 120)
		for _, id in EmployeeLogic.helperPool(Recipes) do
			local r = Recipes.ById[id]
			T.eq(r.tier, "starter", id)
			local manual = math.floor(r.baseReward * Economy.StarMultiplier[2] + 0.5)
			T.truthy(EmployeeLogic.helperCoins(E.Helper, Economy, r) < manual, id .. " pays less than you")
		end
	end)
end)

T.describe("Hiring", function()
	T.it("blocked by tier, level, coins; then hires once and charges", function()
		local data = levelData(3)
		local s = ShopSession.new(deps, data)
		data.coins = 5000
		local ok, err = s:hire("cashier")
		T.eq(ok, false); T.eq(err, "tier")
		data.shopTier = 2
		data.coins = 10
		ok, err = s:hire("cashier"); T.eq(err, "coins")
		data.coins = 1000
		ok, err = s:hire("server"); T.eq(err, "level") -- server needs Lv4
		ok, err = s:hire("cashier"); T.eq(ok, true)
		T.eq(data.coins, 1000 - 180)
		T.eq(data.employees.cashier, true)
		ok, err = s:hire("cashier"); T.eq(err, "owned")
		T.eq(data.coins, 820, "no double charge")
	end)
	T.it("rejects junk ids", function()
		local s = ShopSession.new(deps, levelData(10))
		T.eq(select(2, s:hire(nil)), "bad_arg")
		T.eq(select(2, s:hire({})), "bad_arg")
		T.eq(select(2, s:hire("ceo")), "unknown")
	end)
	T.it("save sanitizer drops non-true entries; old saves get an empty staff list", function()
		local old = DataSchema.migrate({ version = 1, coins = 5 })
		T.eq(next(old.employees), nil)
		T.eq(old.stats.helped, 0)
		local d = DataSchema.migrate({ version = 1, employees = { cashier = true, server = "yes", [1] = true } })
		T.eq(d.employees.cashier, true); T.eq(d.employees.server, nil); T.eq(d.employees[1], nil)
		local bad = DataSchema.migrate({ version = 1, employees = "lots" })
		T.eq(typeof(bad.employees), "table")
	end)
end)

T.describe("Staff perks", function()
	T.it("cashier adds patience and +1 tip on happy drinks, only while working in tier 2+", function()
		local data = levelData(3)
		data.employees.cashier = true
		local s = ShopSession.new(deps, data)
		T.eq(s:perk("patience"), 0, "tier 1: not working yet")
		data.shopTier = 2
		T.eq(s:perk("patience"), 45)
		data.upgrades.comfy_stools = true
		T.eq(s:perk("patience"), 105, "stacks with Comfy Stools")
		s:newOrder(rand, {}, "classic_milk_tea")
		brewClassic(s, 0)
		local r = s:serve()
		T.eq(r.tip, 1)
	end)
	T.it("server pays a seat tip only when hired and working", function()
		local data = levelData(4)
		data.shopTier = 2
		local s = ShopSession.new(deps, data)
		T.eq(s:seatTip(), 0)
		data.employees.server = true
		local before = data.coins
		T.eq(s:seatTip(), 2)
		T.eq(data.coins, before + 2)
		T.eq(data.stats.seatTips, 2)
	end)
	T.it("helper orders are starter-only, never touch the player's order, pay a share, no XP", function()
		local data = levelData(6)
		data.shopTier = 3
		data.employees.junior_barista = true
		local s = ShopSession.new(deps, data)
		local mine = s:newOrder(rand, {}, "classic_milk_tea")
		local seen = {}
		for i = 1, 20 do
			local o = s:helperOrder(function() return (i % 7) / 7 end)
			T.truthy(o.id < 0, "negative id")
			T.eq(Recipes.ById[o.recipeId].tier, "starter")
			seen[o.recipeId] = true
		end
		T.eq(s.order, mine, "player's order untouched")
		local o = s:helperOrder(rand)
		local xp, coins = data.xp, data.coins
		local paid = s:helperServe(o)
		T.truthy(paid >= 1)
		T.eq(data.coins, coins + paid); T.eq(data.xp, xp); T.eq(data.stats.served, 0); T.eq(data.stats.helped, 1)
	end)
	T.it("helper pays nothing when not hired or the tier dropped", function()
		local data = levelData(6)
		data.shopTier = 3
		local s = ShopSession.new(deps, data)
		local o = s:helperOrder(rand)
		T.eq(s:helperServe(o), 0)
		data.employees.junior_barista = true
		data.shopTier = 2
		T.eq(s:helperServe(o), 0)
	end)
	T.it("anti-AFK window", function()
		local H = E.Helper
		T.eq(EmployeeLogic.ownerActive(H, 100, nil), false)
		T.eq(EmployeeLogic.ownerActive(H, 100, 50), true)
		T.eq(EmployeeLogic.ownerActive(H, 100 + H.activeWindow + 1, 100), false)
		T.eq(EmployeeLogic.ownerActive(H, 10, 50), false, "clock went backwards")
	end)
	T.it("helper's cup matches its recipe exactly", function()
		local DrinkLogic = require("src/shared/Logic/DrinkLogic")
		for _, id in Recipes.StarterIds do
			local r = Recipes.ById[id]
			local snap = EmployeeLogic.drinkFor(r, { cup = "cup_regular", ice = "regular", sweet = "regular" })
			local d = { cup = snap.cup, tea = snap.tea, addins = snap.addins, toppings = snap.toppings, sealed = true }
			local m = DrinkLogic.matchRecipe(deps, d)
			T.eq(m and m.id, id)
		end
	end)
end)

T.describe("Staff routes (rc1)", function()
	local L = require("src/shared/Config/CafeLayout")
	local R = require("src/shared/Logic/StaffRoute")
	local seats = { { -14.4, 17 }, { -9.6, 17 }, { 9.6, 17 }, { 14.4, 17 }, { -18, 18.8 }, { -18, 23.2 }, { 18, 18.8 }, { 18, 23.2 } }
	T.it("every leg of the Server's route to every seat stays on a furniture-free path", function()
		for _, seat in seats do
			local route = R.toSeat(L, seat)
			for i = 1, #route - 1 do
				T.truthy(R.legOnPaths(L, route[i], route[i + 1]), string.format("seat %g,%g leg %d", seat[1], seat[2], i))
			end
			local back = R.reverse(route)
			T.eq(back[#back], L.StaffLane.post)
		end
	end)
	T.it("furniture can't be placed on the staff lane", function()
		local FL = require("src/shared/Logic/FurnitureLogic")
		local F = require("src/shared/Config/Furniture")
		local ok, why = FL.canPlace(F, L, {}, { id = "potted_fern", x = -5, z = 19, r = 0 })
		T.eq(ok, false); T.eq(why, "path")
	end)
	T.it("stand-beside point is short of the seat, toward the hub", function()
		local p = R.besideSeat(L, { -14.4, 17 })
		T.truthy(p[1] > -14.4 and p[2] > 17, "moved toward (0,24)")
		T.near(math.sqrt((p[1] + 14.4) ^ 2 + (p[2] - 17) ^ 2), 2.4, 0.01)
	end)
	T.it("staff work counters only count while working; sanitizer cleans them", function()
		local data = levelData(4)
		local s = ShopSession.new(deps, data)
		T.eq(s:staffWorked("server"), 0)
		data.shopTier = 2
		data.employees.server = true
		T.eq(s:staffWorked("server"), 1)
		local d = DataSchema.migrate({ version = 1, staffWork = { server = 3.7, cashier = -2, [5] = 1 } })
		T.eq(d.staffWork.server, 3); T.eq(d.staffWork.cashier, 0); T.eq(d.staffWork[5], nil)
	end)
end)
