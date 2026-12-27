local T = require("tests/TestKit")
local ShopSession = require("src/shared/Logic/ShopSession")
local DataSchema = require("src/shared/Logic/DataSchema")
local EconomyLogic = require("src/shared/Logic/EconomyLogic")
local Economy = require("src/shared/Config/Economy")
local Menu = require("src/shared/Config/Menu")
local Cups = require("src/shared/Config/Cups")
local Customers = require("src/shared/Config/Customers")
local Furniture = require("src/shared/Config/Furniture")
local Recipes = require("src/shared/Config/Recipes")
local J = require("src/shared/Config/Journal")
local Journal = require("src/shared/Logic/Journal")
local Cozy = require("src/shared/Config/Cozy")
local CozyLogic = require("src/shared/Logic/Cozy")
local deps = T.deps()

-- A player who knows every non-secret recipe up to level 6.
local function veteran()
	local data = DataSchema.migrate(nil)
	data.xp = 1e6
	for _, r in Recipes.List do
		if not r.hidden then
			data.recipes[r.id] = { learned = true, made = 0, perfect = 0, best = 0 }
		end
	end
	return data, ShopSession.new(deps, data)
end

T.describe("Menu choice (0.7.2)", function()
	T.it("new drinks start on the menu", function()
		local _, s = veteran()
		T.eq(#s:menuRecipes(), #s:availableRecipes())
		T.eq(s:menuInfo().focused, false)
	end)
	T.it("drinks can be taken off and put back; customers only order from the menu", function()
		local data, s = veteran()
		local all = s:availableRecipes()
		local keep = { all[1], all[2], all[3] }
		local back = all[4]
		for _, id in s:availableRecipes() do
			if not table.find(keep, id) then
				T.truthy(s:setOnMenu(id, false), id)
			end
		end
		T.eq(#s:menuRecipes(), 3)
		local seed = 1
		for _ = 1, 200 do
			local o = s:newOrder(function() seed = (seed * 16807) % 2147483647; return seed / 2147483647 end, { back, back })
			T.truthy(table.find(keep, o.recipeId), o.recipeId)
		end
		T.truthy(table.find(keep, s:dailySpecial(123)), "daily special is on the menu")
		T.truthy(s:setOnMenu(back, true))
		T.eq(#s:menuRecipes(), 4); T.eq(data.menu.off[back], nil)
	end)
	T.it("at least Menu.Min drinks stay on; unknown or locked drinks are refused", function()
		local _, s = veteran()
		local list = s:availableRecipes()
		for i = 1, #list - Menu.Min do
			T.truthy(s:setOnMenu(list[i], false))
		end
		T.eq(select(2, s:setOnMenu(list[#list], false)), "min")
		T.eq(select(2, s:setOnMenu("strawberry_cloud", false)), "unknown")
		T.eq(select(2, s:setOnMenu("not_a_drink", true)), "unknown")
		-- a new player with 3 drinks can't remove any
		local fresh = ShopSession.new(deps, DataSchema.migrate(nil))
		T.eq(select(2, fresh:setOnMenu("classic_milk_tea", false)), "min")
	end)
	T.it("a Focused menu (≤ FocusMax while knowing more) gives bonus XP", function()
		local _, s = veteran()
		local list = s:availableRecipes()
		for i = 1, #list - Menu.FocusMax do
			s:setOnMenu(list[i], false)
		end
		T.eq(s:menuInfo().focused, true)
		local r = Recipes.ById.classic_milk_tea
		local a = EconomyLogic.drinkReward(Economy, r, 3, false, {}, false, { xpBonus = Menu.FocusXpBonus })
		local b = EconomyLogic.drinkReward(Economy, r, 3, false, {}, false, {})
		T.eq(a.xp, math.floor(b.xp * (1 + Menu.FocusXpBonus) + 0.5))
		-- a brand-new player isn't "focused" (they only know 3 drinks)
		T.eq(ShopSession.new(deps, DataSchema.migrate(nil)):menuInfo().focused, false)
	end)
	T.it("a guest's favourite pays the favourite tip on 2-3 stars only", function()
		local r = Recipes.ById.classic_milk_tea
		local a = EconomyLogic.drinkReward(Economy, r, 2, false, {}, false, { favoriteTip = Menu.FavoriteTip })
		local b = EconomyLogic.drinkReward(Economy, r, 2, false, {}, false, {})
		T.eq(a.coins - b.coins, Menu.FavoriteTip)
		T.eq(EconomyLogic.drinkReward(Economy, r, 1, false, {}, false, { favoriteTip = 5 }).coins, EconomyLogic.drinkReward(Economy, r, 1, false, {}, false, {}).coins)
	end)
	T.it("never empty: a broken save that turns everything off still has the full list", function()
		local data, s = veteran()
		for _, id in s:availableRecipes() do data.menu.off[id] = true end
		T.eq(#s:menuRecipes(), #s:availableRecipes())
	end)
end)

T.describe("Cup designs (0.7.2)", function()
	T.it("catalog: unique ids, buyables have price+level, gifts come from real guests", function()
		local custom = {}
		for _, c in Customers do custom[c.id] = true end
		local gifts = 0
		for _, d in Cups.Designs do
			if d.from then
				gifts += 1
				T.truthy(custom[d.from], d.id); T.eq(d.price, nil)
			else
				T.truthy(d.price and d.level, d.id)
			end
			if d.id ~= "plain" then T.truthy(d.sleeve and d.pattern, d.id) end
		end
		T.truthy(gifts >= 3); T.truthy(#Cups.Designs >= 10)
	end)
	T.it("save defaults and sanitizing (old saves, bad ids, equipped must be owned)", function()
		local old = DataSchema.migrate({ version = 1, coins = 1 })
		T.eq(old.cups.equipped, "plain"); T.eq(old.cups.owned.plain, true); T.truthy(old.menu and old.menu.off)
		local bad = DataSchema.migrate({ version = 1, cups = { owned = { kraft = true, [5] = true, x = "yes" }, equipped = "taro_stars" }, menu = { off = { matcha_latte = true, [1] = true } } })
		T.eq(bad.cups.owned.kraft, true); T.eq(bad.cups.owned.x, nil); T.eq(bad.cups.equipped, "plain")
		T.eq(bad.menu.off.matcha_latte, true); T.eq(bad.menu.off[1], nil)
		local ok = DataSchema.migrate({ version = 1, cups = { owned = { kraft = true }, equipped = "kraft" } })
		T.eq(ok.cups.equipped, "kraft")
	end)
	T.it("Best Friends with a guest who has a cup design gifts it, once", function()
		local data = DataSchema.migrate(nil)
		local jdeps = { Furniture = Furniture, Recipes = Recipes, Cups = Cups }
		data.journal.grandma = { met = 1, served = J.Levels[4].served - 1, level = 3 }
		local ups = Journal.serve(Customers, J, jdeps, data, "grandma")
		local got = nil
		for _, u in ups do if u.cup then got = u.cup end end
		T.eq(got, "grandma_floral"); T.eq(data.cups.owned.grandma_floral, true)
		T.eq(#Journal.serve(Customers, J, jdeps, data, "grandma"), 0)
	end)
	T.it("a cup design adds Cozy points and is suggested when nothing else is", function()
		local a = CozyLogic.compute(Cozy, Furniture, {}, nil, nil, "classic", "kraft")
		local b = CozyLogic.compute(Cozy, Furniture, {}, nil, nil, "classic", "plain")
		T.eq(a.score - b.score, Cozy.CupPoints)
	end)
end)
