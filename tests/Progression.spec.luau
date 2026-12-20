-- Catalog integrity + 0.5.0 progression rules: mastery, perfect streak, daily special,
-- collections and personal-best service time.
local T = require("tests/TestKit")
local ShopSession = require("src/shared/Logic/ShopSession")
local DataSchema = require("src/shared/Logic/DataSchema")
local EconomyLogic = require("src/shared/Logic/EconomyLogic")
local DrinkLogic = require("src/shared/Logic/DrinkLogic")
local deps = T.deps()
local Economy = deps.Economy
local Recipes = deps.Recipes
local Ingredients = deps.Ingredients
local rand = function()
	return 0.5
end

-- Build `recipeId` perfectly (3 stars) starting at time t.
local function make(s, recipeId, t)
	local r = Recipes.ById[recipeId]
	assert(s:act("cup", "cup_regular", t))
	if r.tea then
		assert(s:act("brewStart", r.tea, t))
		assert(s:act("brewFinish", 0.95, t + 2))
	end
	for _, a in r.addins do
		assert(s:act("addin", a, t + 2))
	end
	for _, p in r.toppings do
		assert(s:act("topping", p, t + 2))
	end
	assert(s:act("shakeStart", nil, t + 3))
	assert(s:act("shakeFinish", 0.95, t + 5))
	assert(s:act("seal", nil, t + 5))
end

local function veteran()
	local data = DataSchema.migrate(nil)
	data.xp = 1e6 -- max level
	data.stats.served = 10 -- not a first-ever serve
	local s = ShopSession.new(deps, data)
	for _, r in Recipes.List do
		if not r.hidden then
			s:_recipeEntry(r.id).learned = true
		end
	end
	return s, data
end

T.describe("Catalog", function()
	T.it("has the spec's 22 regular recipes plus at least 5 signature ones", function()
		local counts = {}
		for _, r in Recipes.List do
			counts[r.tier] = (counts[r.tier] or 0) + 1
		end
		T.eq(counts.starter, 6); T.eq(counts.intermediate, 8); T.eq(counts.advanced, 8)
		T.truthy((counts.signature or 0) >= 5)
	end)
	T.it("every recipe uses real ingredients that unlock no later than the recipe", function()
		for _, r in Recipes.List do
			local ids = table.clone(r.addins)
			for _, p in r.toppings do table.insert(ids, p) end
			if r.tea then table.insert(ids, r.tea) end
			for _, id in ids do
				local ing = Ingredients.ById[id]
				T.truthy(ing, r.id .. " uses unknown ingredient " .. id)
				T.truthy(ing.unlockLevel <= r.unlockLevel, r.id .. ": " .. id .. " unlocks too late")
			end
			T.truthy(#r.addins <= Ingredients.MaxAddins and #r.toppings <= Ingredients.MaxToppings, r.id .. " overfills the cup")
			T.truthy(r.unlockLevel <= #Economy.LevelXp + 1, r.id .. " needs an unreachable level")
			T.truthy(Recipes.Tiers[1] and r.tier ~= nil, r.id .. " has no tier")
		end
	end)
	T.it("no two recipes share an ingredient set (discovery and grading stay unambiguous)", function()
		for _, r in Recipes.List do
			local d = DrinkLogic.newDrink()
			d.tea = r.tea; d.addins = table.clone(r.addins); d.toppings = table.clone(r.toppings)
			T.eq(DrinkLogic.matchRecipe(deps, d).id, r.id)
		end
	end)
	T.it("every recipe can be built and served for 3 stars", function()
		local s = veteran()
		for _, r in Recipes.List do
			s:newOrder(rand, {}, r.id)
			make(s, r.id, 0)
			local res = s:serve()
			T.truthy(res.accepted and res.evaluation.stars == 3, r.id .. " could not be made perfectly")
		end
	end)
end)

T.describe("Mastery", function()
	T.it("tiers by serve count", function()
		T.eq(EconomyLogic.masteryTier(Economy, 0), 0)
		T.eq(EconomyLogic.masteryTier(Economy, Economy.Mastery[1].made), 1)
		T.eq(EconomyLogic.masteryTier(Economy, 1e9), #Economy.Mastery)
	end)
	T.it("pays a one-time reward on tier-up and a bonus afterwards", function()
		local s, data = veteran()
		local need = Economy.Mastery[1].made
		local ups = 0
		for i = 1, need + 1 do
			s.streak = -100 -- isolate mastery from the streak bonus
			s:newOrder(rand, {}, "classic_milk_tea")
			make(s, "classic_milk_tea", i * 10)
			local r = s:serve()
			if r.masteryUp then
				ups += 1
				T.eq(r.masteryUp, 1); T.eq(r.masteryReward, Economy.Mastery[1].reward)
				T.eq(r.masteryCoins, 0, "bonus starts on the NEXT serve")
			end
			if i == need + 1 then
				T.truthy(r.masteryCoins > 0)
			end
		end
		T.eq(ups, 1)
		T.eq(data.recipes.classic_milk_tea.perfect, need + 1)
	end)
end)

T.describe("Perfect streak", function()
	T.it("bonus starts at the configured length, caps, and resets on a non-perfect serve", function()
		T.eq(EconomyLogic.streakBonus(Economy, Economy.Streak.from - 1), 0)
		T.truthy(EconomyLogic.streakBonus(Economy, Economy.Streak.from) > 0)
		T.eq(EconomyLogic.streakBonus(Economy, 999), Economy.Streak.max)
		local s = veteran()
		for i = 1, Economy.Streak.from do
			s:newOrder(rand, {}, "classic_milk_tea")
			make(s, "classic_milk_tea", i * 10)
			local r = s:serve()
			T.eq(r.streak, i)
			T.eq(r.streakCoins > 0, i >= Economy.Streak.from)
		end
		-- 2-star (unshaken) drink breaks it.
		s:newOrder(rand, {}, "classic_milk_tea")
		s:act("cup", "cup_regular", 0); s:act("brewStart", "black_tea", 0); s:act("brewFinish", 0.9, 2)
		s:act("addin", "milk", 2); s:act("topping", "tapioca", 2); s:act("seal", nil, 2)
		local r = s:serve()
		T.truthy(r.accepted); T.eq(r.streak, 0); T.eq(r.streakCoins, 0)
	end)
	T.it("a remake also resets it", function()
		local s = veteran()
		s.streak = 5
		s:newOrder(rand, {}, "classic_milk_tea")
		s:act("cup", "cup_regular", 0); s:act("addin", "strawberry", 0); s:act("seal", nil, 0)
		T.eq(s:serve().accepted, false); T.eq(s.streak, 0)
	end)
end)

T.describe("Daily special", function()
	T.it("is deterministic and always one of the given recipes", function()
		local ids = { "a", "b", "c", "d" }
		for day = 0, 30 do
			local x = EconomyLogic.dailySpecial(day, ids)
			T.truthy(table.find(ids, x)); T.eq(EconomyLogic.dailySpecial(day, { "d", "c", "b", "a" }), x, "order-independent")
		end
		T.eq(EconomyLogic.dailySpecial(1, {}), nil)
	end)
	T.it("varies across days", function()
		local ids = { "a", "b", "c", "d", "e", "f" }
		local seen = {}
		for day = 0, 13 do seen[EconomyLogic.dailySpecial(day, ids)] = true end
		local n = 0
		for _ in seen do n += 1 end
		T.truthy(n >= 3)
	end)
	T.it("sticks for the day even after learning a recipe, never picks secrets", function()
		local s, data = veteran()
		local first = s:dailySpecial(100)
		T.truthy(first and not Recipes.ById[first].hidden)
		data.recipes.strawberry_cloud = { discovered = true, made = 0, best = 0 }
		T.eq(s:dailySpecial(100), first)
		T.eq(data.special.day, 100)
	end)
	T.it("pays extra coins and XP, but never on the very first drink", function()
		local s = veteran()
		s:newOrder(rand, {}, "classic_milk_tea")
		make(s, "classic_milk_tea", 0)
		local plain = s:serve()
		s.streak = 0
		s:newOrder(rand, {}, "classic_milk_tea")
		make(s, "classic_milk_tea", 10)
		local sp = s:serve(nil, "classic_milk_tea")
		T.truthy(sp.special); T.truthy(sp.specialCoins > 0); T.truthy(sp.xp > plain.xp)
		local fresh = ShopSession.new(deps, DataSchema.migrate(nil))
		fresh:newOrder(rand, {}, "classic_milk_tea")
		make(fresh, "classic_milk_tea", 0)
		T.eq(fresh:serve(nil, "classic_milk_tea").special, false)
	end)
	T.it("makes customers order it more often", function()
		local s = veteran()
		local hits, n = 0, 400
		local i = 0
		local function r()
			i += 1
			return ((i * 0.6180339887) % 1)
		end
		for _ = 1, n do
			if s:newOrder(r, {}, nil, nil, "thai_milk_tea").recipeId == "thai_milk_tea" then hits += 1 end
		end
		T.truthy(hits / n > 1.5 / #s:availableRecipes(), "special should be well above uniform")
	end)
end)

T.describe("Collections and best time", function()
	T.it("completing a book section pays once", function()
		local s, data = veteran()
		local paid = 0
		for _, r in Recipes.List do
			if r.tier == "starter" then
				s:newOrder(rand, {}, r.id)
				make(s, r.id, 0)
				local res = s:serve()
				if res.collection then
					paid += 1
					T.eq(res.collection, "starter"); T.eq(res.collectionReward, Economy.Collections.starter.reward)
				end
			end
		end
		T.eq(paid, 1); T.truthy(data.collections.starter)
		s:newOrder(rand, {}, "classic_milk_tea"); make(s, "classic_milk_tea", 0)
		T.eq(s:serve().collection, nil)
	end)
	T.it("records the fastest 2+ star serve", function()
		local s, data = veteran()
		s:newOrder(rand, {}, "classic_milk_tea", 100); make(s, "classic_milk_tea", 100)
		local a = s:serve(118)
		T.eq(a.seconds, 18); T.eq(a.newBest, false)
		s:newOrder(rand, {}, "classic_milk_tea", 200); make(s, "classic_milk_tea", 200)
		T.eq(s:serve(212).newBest, true)
		s:newOrder(rand, {}, "classic_milk_tea", 300); make(s, "classic_milk_tea", 300)
		T.eq(s:serve(330).newBest, nil)
		T.eq(data.recipes.classic_milk_tea.bestTime, 12)
	end)
end)

T.describe("Palette", function()
	T.it("every text color passes WCAG AA (4.5:1) on Cream and CreamLight panels", function()
		local Palette = require("src/shared/Config/Palette")
		local function lum(hex)
			local c = {}
			for i = 0, 2 do
				local v = tonumber(hex:sub(2 + i * 2, 3 + i * 2), 16) / 255
				c[i + 1] = if v <= 0.03928 then v / 12.92 else ((v + 0.055) / 1.055) ^ 2.4
			end
			return 0.2126 * c[1] + 0.7152 * c[2] + 0.0722 * c[3]
		end
		local function ratio(a, b)
			local x, y = lum(a), lum(b)
			return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05)
		end
		for _, text in { "Ink", "InkSoft", "BrownSugar" } do
			for _, bg in { "Cream", "CreamLight" } do
				local r = ratio(Palette[text], Palette[bg])
				T.truthy(r >= 4.5, string.format("%s on %s is %.2f:1", text, bg, r))
			end
		end
	end)
end)
