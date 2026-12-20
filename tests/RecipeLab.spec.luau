local T = require("tests/TestKit")
local ShopSession = require("src/shared/Logic/ShopSession")
local DataSchema = require("src/shared/Logic/DataSchema")
local RecipeLab = require("src/shared/Logic/RecipeLab")
local deps = T.deps()

local function session(xp)
	local data = DataSchema.defaults()
	data.xp = xp or 0
	return ShopSession.new(deps, data), data
end
local function drink(tea, addins, toppings)
	return { tea = tea, addins = addins or {}, toppings = toppings or {}, cup = "cup_regular" }
end

T.describe("Recipe Lab", function()
	T.it("empty cup → empty; starter recipe → known", function()
		local s = session()
		s.drink = drink(nil)
		T.eq(s:labTest().kind, "empty")
		s.drink = drink("black_tea", { "milk" }, { "tapioca" })
		local r = s:labTest()
		T.eq(r.kind, "known"); T.eq(r.recipeId, "classic_milk_tea")
	end)
	T.it("secret recipe: discovered once with its reward; testing again pays nothing", function()
		local s, data = session(deps.Economy.LevelXp[1]) -- level 2
		T.truthy(s:level() >= 2)
		local secret = deps.Recipes.ById.strawberry_cloud
		s.drink = drink(nil, { "milk", "strawberry" }, { "cream_foam" })
		local before = data.coins
		local r = s:labTest()
		T.eq(r.kind, "secret"); T.eq(r.discovered, true); T.eq(r.coins, secret.discoveryReward)
		T.eq(data.coins, before + secret.discoveryReward)
		T.truthy(data.recipes.strawberry_cloud.discovered)
		local again = s:labTest()
		T.eq(again.kind, "known"); T.eq(data.coins, before + secret.discoveryReward)
		-- sealing the same drink later can't pay twice either
		T.eq(s:_discover(secret), false)
	end)
	T.it("lab never changes the drink", function()
		local s = session()
		s.drink = drink("green_tea", { "milk" }, { "tapioca" })
		local snap = table.concat(s.drink.addins, ",") .. table.concat(s.drink.toppings, ",") .. s.drink.tea
		s:labTest()
		T.eq(table.concat(s.drink.addins, ",") .. table.concat(s.drink.toppings, ",") .. s.drink.tea, snap)
	end)
	T.it("above your level: too_early, no discovery", function()
		local s, data = session(0)
		s.drink = drink("oolong_tea", { "milk", "mango" }, { "pudding" }) -- golden_mango, level 6
		local r = s:labTest()
		T.eq(r.kind, "too_early"); T.eq(r.level, 6)
		T.eq(data.recipes.golden_mango, nil)
	end)
	T.it("unlearned menu recipe at your level → learnable (no free unlock)", function()
		local s, data = session(10 ^ 6)
		local target
		for _, r in deps.Recipes.List do
			if not r.hidden and r.unlockCost > 0 then target = r break end
		end
		s.drink = drink(target.tea, table.clone(target.addins), table.clone(target.toppings))
		local r = s:labTest()
		T.eq(r.kind, "learnable"); T.eq(r.recipeId, target.id)
		T.truthy(not (data.recipes[target.id] and data.recipes[target.id].learned), "lab doesn't teach it for free")
	end)
	T.it("near a secret: progress count + nudge, never the name or ingredient list", function()
		local s = session(deps.Economy.LevelXp[1])
		s.drink = drink(nil, { "milk", "strawberry" }, { "tapioca" }) -- strawberry_cloud with the wrong topping
		local r = s:labTest()
		T.eq(r.kind, "close"); T.eq(r.matched, 2); T.eq(r.total, 3)
		T.eq(r.nudge, RecipeLab.Nudges.topping)
		T.eq(r.recipeId, nil)
		s.drink = drink("black_tea", { "milk", "strawberry" }, { "cream_foam" })
		T.eq(s:labTest().nudge, RecipeLab.Nudges.tea)
	end)
	T.it("compare counts shared / total / extras", function()
		local shared, total, extra, off = RecipeLab.compare(deps.Recipes.ById.classic_milk_tea, drink("black_tea", { "milk", "mango" }, { "tapioca" }))
		T.eq(shared, 3); T.eq(total, 3); T.eq(extra, 1); T.eq(off, "extra")
	end)
end)
