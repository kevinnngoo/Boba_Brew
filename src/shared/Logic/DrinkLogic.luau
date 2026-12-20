--!strict
-- Pure drink rules: building a drink step by step, scoring it against an order, and matching
-- recipes for discovery. No Roblox APIs: dependencies are passed in, so this is unit-testable.
-- The SERVER runs these rules authoritatively; the client only mirrors state for visuals.

local DrinkLogic = {}

export type Drink = {
	cup: string?,
	tea: string?,
	brewQuality: number?,
	pendingTea: string?,
	brewStartedAt: number?,
	addins: { string },
	toppings: { string },
	ice: string?,
	sweet: string?,
	shakeQuality: number?,
	shakeStartedAt: number?,
	sealed: boolean,
}

export type Order = {
	id: number,
	recipeId: string,
	cup: string,
	ice: string,
	sweet: string,
}

export type Deps = {
	Ingredients: any,
	Recipes: any,
	Economy: any,
}

export type Evaluation = {
	accuracy: number,
	quality: number,
	stars: number, -- 0 = not accepted (remake requested)
	accepted: boolean,
	perfect: boolean,
	missing: { string },
	extras: { string },
	notes: { string },
}

function DrinkLogic.newDrink(): Drink
	return { addins = {}, toppings = {}, sealed = false }
end

local function contains(list: { string }, v: string): boolean
	return table.find(list, v) ~= nil
end

local function clamp01(x: any): number
	if typeof(x) ~= "number" or x ~= x then
		return 0
	end
	return math.clamp(x, 0, 1)
end

function DrinkLogic.hasLiquid(d: Drink): boolean
	return d.tea ~= nil or #d.addins > 0
end

-- Apply one player action. Returns (ok, errorCode). Mutates `drink` only when ok.
-- ctx = { level: number, now: number, minBrew: number, minShake: number }
function DrinkLogic.apply(deps: Deps, drink: Drink, action: string, arg: any, ctx: { level: number, now: number }): (boolean, string?)
	local Ingredients = deps.Ingredients
	local Economy = deps.Economy

	local function usable(id: any, category: string): (boolean, string?)
		if typeof(id) ~= "string" then
			return false, "bad_arg"
		end
		local ing = Ingredients.ById[id]
		if not ing or ing.category ~= category then
			return false, "bad_ingredient"
		end
		if ing.unlockLevel > ctx.level then
			return false, "locked"
		end
		return true
	end

	if action == "trash" then
		local fresh = DrinkLogic.newDrink()
		table.clear(drink :: any)
		for k, v in fresh :: any do
			(drink :: any)[k] = v
		end
		return true
	end

	if action == "cup" then
		if drink.cup ~= nil then
			return false, "already_has_cup"
		end
		local ok, err = usable(arg, "cup")
		if not ok then
			return false, err
		end
		drink.cup = arg
		return true
	end

	-- Everything below needs a cup that is not sealed yet.
	if drink.cup == nil then
		return false, "need_cup"
	end
	if drink.sealed then
		return false, "already_sealed"
	end

	if action == "brewStart" then
		if drink.tea ~= nil then
			return false, "already_has_tea"
		end
		local ok, err = usable(arg, "tea")
		if not ok then
			return false, err
		end
		drink.pendingTea = arg
		drink.brewStartedAt = ctx.now
		return true
	elseif action == "brewFinish" then
		if drink.pendingTea == nil or drink.brewStartedAt == nil then
			return false, "not_brewing"
		end
		if ctx.now - drink.brewStartedAt < Economy.MinBrewSeconds then
			return false, "too_fast"
		end
		drink.tea = drink.pendingTea
		drink.brewQuality = clamp01(arg)
		drink.pendingTea = nil
		drink.brewStartedAt = nil
		return true
	elseif action == "addin" then
		local ok, err = usable(arg, "addin")
		if not ok then
			return false, err
		end
		if contains(drink.addins, arg) then
			return false, "duplicate"
		end
		if #drink.addins >= Ingredients.MaxAddins then
			return false, "cup_full"
		end
		table.insert(drink.addins, arg)
		return true
	elseif action == "topping" then
		local ok, err = usable(arg, "topping")
		if not ok then
			return false, err
		end
		if contains(drink.toppings, arg) then
			return false, "duplicate"
		end
		if #drink.toppings >= Ingredients.MaxToppings then
			return false, "cup_full"
		end
		table.insert(drink.toppings, arg)
		return true
	elseif action == "remove" then
		-- Undo a mistaken add-in/topping without trashing the whole drink.
		if typeof(arg) ~= "string" then
			return false, "bad_arg"
		end
		for _, field in { "addins", "toppings" } do
			local list: { string } = (drink :: any)[field]
			local i = table.find(list, arg)
			if i then
				table.remove(list, i)
				return true
			end
		end
		return false, "not_in_cup"
	elseif action == "ice" then
		if typeof(arg) ~= "string" or not Ingredients.levelIndex(Ingredients.IceLevels, arg) then
			return false, "bad_arg"
		end
		drink.ice = arg
		return true
	elseif action == "sweet" then
		if typeof(arg) ~= "string" or not Ingredients.levelIndex(Ingredients.SweetLevels, arg) then
			return false, "bad_arg"
		end
		drink.sweet = arg
		return true
	elseif action == "shakeStart" then
		if not DrinkLogic.hasLiquid(drink) then
			return false, "empty_cup"
		end
		drink.shakeStartedAt = ctx.now
		return true
	elseif action == "shakeFinish" then
		if drink.shakeStartedAt == nil then
			return false, "not_shaking"
		end
		if ctx.now - drink.shakeStartedAt < Economy.MinShakeSeconds then
			return false, "too_fast"
		end
		drink.shakeQuality = math.max(drink.shakeQuality or 0, clamp01(arg))
		drink.shakeStartedAt = nil
		return true
	elseif action == "seal" then
		if not DrinkLogic.hasLiquid(drink) then
			return false, "empty_cup"
		end
		if drink.pendingTea ~= nil then
			return false, "still_brewing"
		end
		drink.ice = drink.ice or "regular"
		drink.sweet = drink.sweet or "regular"
		drink.sealed = true
		return true
	end

	return false, "unknown_action"
end

local function levelScore(levels: { string }, want: string, got: string?, Ingredients: any): number
	if got == nil then
		got = "regular"
	end
	local a = Ingredients.levelIndex(levels, want) or 0
	local b = Ingredients.levelIndex(levels, got :: string) or 0
	local diff = math.abs(a - b)
	if diff == 0 then
		return 1
	elseif diff == 1 then
		return 0.5
	end
	return 0
end

-- Score a sealed drink against an order.
function DrinkLogic.evaluate(deps: Deps, drink: Drink, order: Order): Evaluation
	local Ingredients, Recipes, Economy = deps.Ingredients, deps.Recipes, deps.Economy
	local recipe = Recipes.ById[order.recipeId]
	assert(recipe, "unknown recipe " .. tostring(order.recipeId))

	local earned, total = 0, 0
	local missing, extras, notes = {}, {}, {}

	-- Tea base
	total += 1
	if recipe.tea == drink.tea then
		earned += 1
	else
		if recipe.tea then
			table.insert(missing, recipe.tea)
		end
		if drink.tea then
			table.insert(extras, drink.tea)
		end
	end

	for _, field in { "addins", "toppings" } do
		local want: { string } = (recipe :: any)[field]
		local got: { string } = (drink :: any)[field]
		for _, id in want do
			total += 1
			if contains(got, id) then
				earned += 1
			else
				table.insert(missing, id)
			end
		end
		for _, id in got do
			if not contains(want, id) then
				total += 1 -- extras dilute accuracy
				table.insert(extras, id)
			end
		end
	end

	-- Cup size (half weight)
	total += 0.5
	if drink.cup == order.cup then
		earned += 0.5
	else
		table.insert(notes, "cup")
	end

	total += 1
	local ice = levelScore(Ingredients.IceLevels, order.ice, drink.ice, Ingredients)
	earned += ice
	if ice < 1 then
		table.insert(notes, "ice")
	end
	total += 1
	local sweet = levelScore(Ingredients.SweetLevels, order.sweet, drink.sweet, Ingredients)
	earned += sweet
	if sweet < 1 then
		table.insert(notes, "sweet")
	end

	local accuracy = if total > 0 then earned / total else 0

	local shake = drink.shakeQuality or 0.3 -- unshaken drinks are a bit flat, not ruined
	if drink.shakeQuality == nil then
		table.insert(notes, "unshaken")
	end
	local quality = if recipe.tea then (drink.brewQuality or 0) * 0.5 + shake * 0.5 else shake

	local accepted = accuracy >= Economy.AcceptAccuracy
	local stars = 0
	if accepted then
		stars = 1
		if accuracy >= 0.999 then
			stars = 2
			if quality >= Economy.BonusStarQuality then
				stars = 3
			end
		end
	end

	return {
		accuracy = accuracy,
		quality = quality,
		stars = stars,
		accepted = accepted,
		perfect = stars == 3,
		missing = missing,
		extras = extras,
		notes = notes,
	}
end

local function sameSet(a: { string }, b: { string }): boolean
	if #a ~= #b then
		return false
	end
	for _, v in a do
		if not contains(b, v) then
			return false
		end
	end
	return true
end

-- Which recipe (if any) does this drink's ingredient set make? Ignores cup/ice/sweet.
function DrinkLogic.matchRecipe(deps: Deps, drink: Drink): any?
	for _, r in deps.Recipes.List do
		if r.tea == drink.tea and sameSet(r.addins, drink.addins) and sameSet(r.toppings, drink.toppings) then
			return r
		end
	end
	return nil
end

-- Pick an order for a customer. `rand()` returns [0,1). `available` = recipe ids the shop can make.
function DrinkLogic.makeOrder(deps: Deps, id: number, rand: () -> number, available: { string }, favorites: { string }, level: number): Order
	assert(#available > 0, "no recipes available")
	local pool = {}
	for _, rid in available do
		-- Each time a recipe appears in `favorites` it gets 2 more tickets (a favorite = 3x as likely).
		local w = 1
		for _, f in favorites do
			if f == rid then
				w += 2
			end
		end
		for _ = 1, w do
			table.insert(pool, rid)
		end
	end
	local recipeId = pool[math.floor(rand() * #pool) + 1]

	local function weighted(levels: { string }, weights: { number }): string
		local sum = 0
		for _, w in weights do
			sum += w
		end
		local x = rand() * sum
		for i, w in weights do
			x -= w
			if x < 0 then
				return levels[i]
			end
		end
		return levels[#levels]
	end

	local I = deps.Ingredients
	-- Early levels: mostly "regular" so new players learn the basics first.
	local variety = if level <= 1 then 0.15 elseif level <= 3 then 0.35 else 0.5
	local r = 1 - variety
	local ice = weighted(I.IceLevels, { variety * 0.2, variety * 0.4, r, variety * 0.4 })
	local sweet = weighted(I.SweetLevels, { variety * 0.2, variety * 0.5, r, variety * 0.3 })
	local cup = if level >= 2 and rand() < 0.25 then "cup_large" else "cup_regular"
	return { id = id, recipeId = recipeId, cup = cup, ice = ice, sweet = sweet }
end

-- Plain-data copy safe to send to clients.
function DrinkLogic.snapshot(d: Drink): { [string]: any }
	return {
		cup = d.cup,
		tea = d.tea,
		brewing = d.pendingTea,
		addins = table.clone(d.addins),
		toppings = table.clone(d.toppings),
		ice = d.ice,
		sweet = d.sweet,
		shaken = d.shakeQuality ~= nil,
		sealed = d.sealed,
	}
end

return DrinkLogic
