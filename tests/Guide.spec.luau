local T = require("tests/TestKit")
local Guide = require("src/shared/Logic/Guide")
local deps = T.deps()
local classic = deps.Recipes.ById.classic_milk_tea
local brownSugar = deps.Recipes.ById.brown_sugar_boba
local order = { recipeId = "classic_milk_tea", cup = "cup_regular", ice = "regular", sweet = "half" }

T.describe("Guide.nextStation", function()
	T.it("walks the full classic flow in order", function()
		local d = { addins = {}, toppings = {} }
		T.eq(Guide.nextStation(classic, order, d), "Brewer")
		d.cup = "cup_regular"; T.eq(Guide.nextStation(classic, order, d), "Brewer")
		d.tea = "black_tea"; T.eq(Guide.nextStation(classic, order, d), "Mixins")
		d.addins = { "milk" }; T.eq(Guide.nextStation(classic, order, d), "Toppings")
		d.toppings = { "tapioca" }; T.eq(Guide.nextStation(classic, order, d), "IceSugar")
		d.ice = "regular"; d.sweet = "half"; T.eq(Guide.nextStation(classic, order, d), "ShakeSeal")
		d.shaken = true; T.eq(Guide.nextStation(classic, order, d), "ShakeSeal")
		d.sealed = true; T.eq(Guide.nextStation(classic, order, d), "Counter")
	end)
	T.it("skips the tea step for tea-less recipes", function()
		local d = { cup = "cup_regular", addins = {}, toppings = {} }
		T.eq(Guide.nextStation(brownSugar, order, d), "Mixins")
	end)
	T.it("nil without an order", function()
		T.eq(Guide.nextStation(nil, nil, nil), nil)
	end)
	T.it("checklist + extras", function()
		local d = { cup = "cup_regular", tea = "black_tea", addins = { "milk", "strawberry" }, toppings = {} }
		local done = 0
		for _, c in Guide.checklist(classic, order, d) do
			if c.done then done += 1 end
		end
		T.eq(done, 3) -- cup, tea, milk
		T.eq(Guide.extras(classic, d)[1], "strawberry")
	end)
end)
return T
