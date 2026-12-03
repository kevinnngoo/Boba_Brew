-- Economy simulation: drives the REAL ShopSession rules with simulated players.
-- Run from repo root: tools/luau-runner/target/release/luau-runner tools/economy_sim.luau
-- Outputs milestone times for 3 play styles, averaged over many seeded runs.
-- Assumptions (drink time, accuracy, quality) are hypotheses: replace with playtest data.

local ShopSession = require("src/shared/Logic/ShopSession")
local DataSchema = require("src/shared/Logic/DataSchema")
local Recipes = require("src/shared/Config/Recipes")
local Economy = require("src/shared/Config/Economy")
local Ingredients = require("src/shared/Config/Ingredients")
local deps = { Recipes = Recipes, Economy = Economy, Ingredients = Ingredients }

local profiles = {
	{ name = "Casual (age ~9, first session)", drinkSec = 70, pMinor = 0.30, pReject = 0.10, quality = 0.55 },
	{ name = "Average", drinkSec = 50, pMinor = 0.15, pReject = 0.04, quality = 0.72 },
	{ name = "Skilled", drinkSec = 34, pMinor = 0.05, pReject = 0.01, quality = 0.9 },
}
local SESSION_MIN = 120
local RUNS = 200

local function lcg(seed)
	local s = seed
	return function()
		s = (s * 1103515245 + 12345) % 2147483648
		return s / 2147483648
	end
end

local function brew(s, order, t, rand, p)
	local recipe = Recipes.ById[order.recipeId]
	local roll = rand()
	s:act("cup", order.cup, t)
	if recipe.tea then
		s:act("brewStart", recipe.tea, t)
		s:act("brewFinish", math.clamp(p.quality + (rand() - 0.5) * 0.4, 0, 1), t + 3)
	end
	for _, a in recipe.addins do s:act("addin", a, t + 4) end
	if roll < p.pReject then
		s:act("addin", recipe.addins[1] == "strawberry" and "milk" or "strawberry", t + 4) -- wrong extra
		s:act("trash", nil, t + 4); s:act("cup", order.cup, t + 4); s:act("addin", "brown_sugar", t + 4)
	end
	for _, tp in recipe.toppings do s:act("topping", tp, t + 5) end
	s:act("ice", if roll < p.pReject + p.pMinor then (order.ice == "regular" and "less" or "regular") else order.ice, t + 6)
	s:act("sweet", order.sweet, t + 6)
	s:act("shakeStart", nil, t + 7)
	s:act("shakeFinish", math.clamp(p.quality + (rand() - 0.5) * 0.4, 0, 1), t + 9)
	s:act("seal", nil, t + 10)
end

-- Simple greedy shopper: buys the cheapest affordable recipe OR upgrade as soon as possible.
local function shop(s, t, log)
	local bought = true
	while bought do
		bought = false
		local best, bestCost, kind = nil, math.huge, nil
		for _, r in Recipes.List do
			local e = s.data.recipes[r.id]
			if not r.hidden and not (e and e.learned) and r.unlockLevel <= s:level() and r.unlockCost < bestCost and s.data.coins >= r.unlockCost then
				best, bestCost, kind = r.id, r.unlockCost, "recipe"
			end
		end
		do
			for _, u in Economy.Upgrades do
				if not s.data.upgrades[u.id] and u.unlockLevel <= s:level() and u.cost < bestCost and s.data.coins >= u.cost then
					best, bestCost, kind = u.id, u.cost, "upgrade"
				end
			end
		end
		if best then
			local ok = if kind == "recipe" then s:learnRecipe(best) else s:buyUpgrade(best)
			if ok then
				bought = true
				table.insert(log, { t = t, kind = kind, id = best, cost = bestCost })
			end
		end
	end
end

local function simulate(p, seed)
	local rand = lcg(seed)
	local data = DataSchema.migrate(nil)
	local s = ShopSession.new(deps, data)
	local t, log = 0, {}
	local m = { firstDrink = nil, firstPurchase = nil, firstRecipe = nil, bigUpgrade = nil }
	local levelAt = {}
	local earned = 0
	local snapshots = {}
	t += 20 -- spawn, walk in, tutorial intro
	local customerFavs = { "classic_milk_tea" }
	while t < SESSION_MIN * 60 do
		local order = s:newOrder(rand, customerFavs, if data.stats.served == 0 then "classic_milk_tea" else nil)
		local accepted = false
		while not accepted do
			brew(s, order, t, rand, p)
			t += p.drinkSec * (0.8 + rand() * 0.4)
			local before = data.coins
			local r = s:serve()
			accepted = r.accepted
			if accepted then
				earned += data.coins - before
				m.firstDrink = m.firstDrink or t
				if r.leveledUp then levelAt[r.level] = t end
			end
		end
		t += Economy.CustomerSpawnDelay[1] + rand() * (Economy.CustomerSpawnDelay[2] - Economy.CustomerSpawnDelay[1])
		local n = #log
		shop(s, t, log)
		for i = n + 1, #log do
			local e = log[i]
			m.firstPurchase = m.firstPurchase or e.t
			if e.kind == "recipe" then m.firstRecipe = m.firstRecipe or e.t end
			if e.cost >= 350 then m.bigUpgrade = m.bigUpgrade or e.t end
		end
		for _, mark in { 30, 60, 120 } do
			if not snapshots[mark] and t >= mark * 60 then
				snapshots[mark] = { coins = data.coins, level = s:level(), earned = earned, served = data.stats.served }
			end
		end
	end
	return m, levelAt, snapshots, log
end

local function fmtMin(x)
	return if x then string.format("%5.1f min", x / 60) else "   never "
end

print(string.format("Boba Brew economy simulation: %d runs x %d min per profile\n", RUNS, SESSION_MIN))
for _, p in profiles do
	local agg = { firstDrink = 0, firstPurchase = 0, firstRecipe = 0, bigUpgrade = 0 }
	local cnt = { firstDrink = 0, firstPurchase = 0, firstRecipe = 0, bigUpgrade = 0 }
	local lv = {}
	local snaps = { [30] = { 0, 0, 0, 0 }, [60] = { 0, 0, 0, 0 }, [120] = { 0, 0, 0, 0 } }
	for run = 1, RUNS do
		local m, levelAt, s = simulate(p, run * 7919)
		for k, v in m do
			agg[k] += v; cnt[k] += 1
		end
		for l, t in levelAt do
			lv[l] = lv[l] or { 0, 0 }
			lv[l][1] += t; lv[l][2] += 1
		end
		for mark, sn in s do
			local a = snaps[mark]
			a[1] += sn.coins; a[2] += sn.level; a[3] += sn.earned; a[4] += sn.served
		end
	end
	print("== " .. p.name .. string.format(" (%ds/drink, quality %.2f)", p.drinkSec, p.quality))
	for _, k in { "firstDrink", "firstPurchase", "firstRecipe", "bigUpgrade" } do
		print(string.format("  %-14s %s  (%d/%d runs)", if k == "bigUpgrade" then "350+ purchase" else k, fmtMin(cnt[k] > 0 and agg[k] / cnt[k] or nil), cnt[k], RUNS))
	end
	local lvLine = "  levels:"
	for l = 2, #Economy.LevelXp + 1 do
		if lv[l] then
			lvLine ..= string.format(" L%d@%.0fm", l, lv[l][1] / lv[l][2] / 60)
		end
	end
	print(lvLine)
	for _, mark in { 30, 60, 120 } do
		local a = snaps[mark]
		print(string.format("  @%3d min: unspent %4.0f coins, earned %5.0f, level %.1f, drinks %.0f", mark, a[1] / RUNS, a[3] / RUNS, a[2] / RUNS, a[4] / RUNS))
	end
	print()
end
