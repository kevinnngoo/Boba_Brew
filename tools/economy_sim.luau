-- Economy simulation: drives the REAL ShopSession rules with simulated players.
-- Run from repo root: tools/luau-runner/target/release/luau-runner tools/economy_sim.luau
-- Outputs milestone times for 3 play styles, averaged over many seeded runs.
-- Assumptions (drink time, accuracy, quality) are hypotheses: replace with playtest data.

local ShopSession = require("src/shared/Logic/ShopSession")
local DataSchema = require("src/shared/Logic/DataSchema")
local Recipes = require("src/shared/Config/Recipes")
local Economy = require("src/shared/Config/Economy")
local Ingredients = require("src/shared/Config/Ingredients")
local Themes = require("src/shared/Config/Themes")
local Employees = require("src/shared/Config/Employees")
local deps = { Recipes = Recipes, Economy = Economy, Ingredients = Ingredients, Themes = Themes, Employees = Employees }
-- 0.7 staff assumptions: every accepted guest finds a seat (Server tip), and the Junior Barista
-- finishes one drink per HELPER_CYCLE seconds while the player keeps playing (sim never goes AFK).
local HELPER_CYCLE = Employees.Helper.workSeconds + Employees.Helper.restSeconds + 6
local WALK_IN = 5 -- seconds for a new customer to walk to the counter (tier 1)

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

-- Shopping policies:
--  "cheapest": buys the cheapest affordable recipe/upgrade/theme as soon as possible.
--  "goal":     same, but saves for the next staff hire first, then for the shop expansion once unlocked.
local function shop(s, t, log, policy)
	local bought = true
	while bought do
		bought = false
		-- Staff are a goal of their own: hire the cheapest available one before saving for the next tier.
		local hireNext = nil
		for _, e in Employees.List do
			if not s.data.employees[e.id] and s.data.shopTier >= e.tier and s:level() >= e.unlockLevel and (hireNext == nil or e.cost < hireNext.cost) then
				hireNext = e
			end
		end
		if hireNext and policy == "goal" then
			if s.data.coins >= hireNext.cost and s:hire(hireNext.id) then
				table.insert(log, { t = t, kind = "hire", id = hireNext.id, cost = hireNext.cost })
				bought = true
				continue
			end
			return
		end
		local nextTier = Economy.ShopTiers[s.data.shopTier + 1]
		if nextTier and s:level() >= nextTier.unlockLevel and (policy == "goal" or s.data.coins >= nextTier.cost) then
			if s.data.coins >= nextTier.cost and s:expand() then
				table.insert(log, { t = t, kind = "expand", id = "tier" .. nextTier.tier, cost = nextTier.cost })
				bought = true
				continue
			elseif policy == "goal" then
				return
			end
		end
		local best, bestCost, kind = nil, math.huge, nil
		local function consider(id, cost, lvl, k)
			if lvl <= s:level() and cost < bestCost and s.data.coins >= cost then
				best, bestCost, kind = id, cost, k
			end
		end
		for _, r in Recipes.List do
			local e = s.data.recipes[r.id]
			if not r.hidden and not (e and e.learned) then consider(r.id, r.unlockCost, r.unlockLevel, "recipe") end
		end
		for _, u in Economy.Upgrades do
			if not s.data.upgrades[u.id] then consider(u.id, u.cost, u.unlockLevel, "upgrade") end
		end
		for _, th in Themes.List do
			if th.cost > 0 and not s.data.cosmetics.owned[th.id] then consider(th.id, th.cost, th.unlockLevel, "theme") end
		end
		for _, e in Employees.List do
			if not s.data.employees[e.id] and s.data.shopTier >= e.tier then consider(e.id, e.cost, e.unlockLevel, "hire") end
		end
		if best then
			local ok
			if kind == "recipe" then ok = s:learnRecipe(best) elseif kind == "upgrade" then ok = s:buyUpgrade(best) elseif kind == "hire" then ok = s:hire(best) else ok = s:theme(best) end
			if ok then
				bought = true
				table.insert(log, { t = t, kind = kind, id = best, cost = bestCost })
			end
		end
	end
end

local function simulate(p, seed, policy)
	local rand = lcg(seed)
	local data = DataSchema.migrate(nil)
	local s = ShopSession.new(deps, data)
	local t, log = 0, {}
	local m = { firstDrink = nil, firstPurchase = nil, firstRecipe = nil, bigUpgrade = nil, expand = nil, firstHire = nil, tier3 = nil }
	local helperClock = nil
	local levelAt = {}
	local earned = 0
	local snapshots = {}
	t += 20 -- spawn, walk in, tutorial intro
	local customerFavs = { "classic_milk_tea" }
	while t < SESSION_MIN * 60 do
		-- Daily special as the live game does it (day 0 for the whole sim session).
		local special = s:dailySpecial(0)
		local order = s:newOrder(rand, customerFavs, if data.stats.served == 0 then "classic_milk_tea" else nil, t, special)
		local accepted = false
		while not accepted do
			brew(s, order, t, rand, p)
			t += p.drinkSec * (0.8 + rand() * 0.4)
			local before = data.coins
			local r = s:serve(t, special)
			accepted = r.accepted
			if accepted then
				s:seatTip()
				earned += data.coins - before
				m.firstDrink = m.firstDrink or t
				if r.leveledUp then levelAt[r.level] = t end
			end
		end
		if s:queueSize() >= 2 then
			t += 1 -- next customer is already waiting in line
		else
			t += WALK_IN + Economy.CustomerSpawnDelay[1] + rand() * (Economy.CustomerSpawnDelay[2] - Economy.CustomerSpawnDelay[1])
		end
		if s:isWorking("junior_barista") then
			helperClock = helperClock or t
			while t - helperClock >= HELPER_CYCLE do
				helperClock += HELPER_CYCLE
				earned += s:helperServe(s:helperOrder(rand))
			end
		end
		local n = #log
		shop(s, t, log, policy)
		for i = n + 1, #log do
			local e = log[i]
			m.firstPurchase = m.firstPurchase or e.t
			if e.kind == "recipe" then m.firstRecipe = m.firstRecipe or e.t end
			if e.cost >= 350 then m.bigUpgrade = m.bigUpgrade or e.t end
			if e.kind == "expand" and e.id == "tier2" then m.expand = m.expand or e.t end
			if e.kind == "expand" and e.id == "tier3" then m.tier3 = m.tier3 or e.t end
			if e.kind == "hire" then m.firstHire = m.firstHire or e.t end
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

print(string.format("Boba Brew economy simulation: %d runs x %d min per profile x 2 shopping policies\n", RUNS, SESSION_MIN))
for _, policy in { "cheapest", "goal" } do
print("######## policy: " .. policy .. (if policy == "goal" then " (saves for the next staff hire, then the shop expansion)" else " (buys the cheapest thing it can)"))
for _, p in profiles do
	local keys = { "firstDrink", "firstPurchase", "firstRecipe", "bigUpgrade", "expand", "firstHire", "tier3" }
	local agg, cnt = {}, {}
	for _, k in keys do agg[k] = 0; cnt[k] = 0 end
	local lv = {}
	local snaps = { [30] = { 0, 0, 0, 0 }, [60] = { 0, 0, 0, 0 }, [120] = { 0, 0, 0, 0 } }
	for run = 1, RUNS do
		local m, levelAt, s = simulate(p, run * 7919, policy)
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
	local labels = { bigUpgrade = "350+ purchase", expand = "tier 2 shop", firstHire = "first staff hire", tier3 = "tier 3 café" }
	for _, k in keys do
		print(string.format("  %-14s %s  (%d/%d runs)", labels[k] or k, fmtMin(cnt[k] > 0 and agg[k] / cnt[k] or nil), cnt[k], RUNS))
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
end
