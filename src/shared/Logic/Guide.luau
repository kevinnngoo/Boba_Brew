--!strict
-- Pure helper: given an order and the current drink snapshot, which station is next, and
-- which order components are done? Drives the station marker, order checklist and tutorial.
local Guide = {}

export type Check = { kind: string, id: string, done: boolean }

function Guide.checklist(recipe: any, order: any, drink: any): { Check }
	local out: { Check } = {}
	local d = drink or { addins = {}, toppings = {} }
	table.insert(out, { kind = "cup", id = order.cup, done = d.cup == order.cup })
	if recipe.tea then
		table.insert(out, { kind = "tea", id = recipe.tea, done = d.tea == recipe.tea })
	end
	for _, id in recipe.addins do
		table.insert(out, { kind = "addin", id = id, done = table.find(d.addins, id) ~= nil })
	end
	for _, id in recipe.toppings do
		table.insert(out, { kind = "topping", id = id, done = table.find(d.toppings, id) ~= nil })
	end
	table.insert(out, { kind = "ice", id = order.ice, done = d.ice == order.ice })
	table.insert(out, { kind = "sweet", id = order.sweet, done = d.sweet == order.sweet })
	table.insert(out, { kind = "shake", id = "shake", done = d.shaken == true })
	table.insert(out, { kind = "seal", id = "seal", done = d.sealed == true })
	return out
end

-- Ingredients in the cup that the order does NOT want (so the UI can offer "take it out").
function Guide.extras(recipe: any, drink: any): { string }
	local out = {}
	if not drink then
		return out
	end
	for _, id in drink.addins do
		if not table.find(recipe.addins, id) then
			table.insert(out, id)
		end
	end
	for _, id in drink.toppings do
		if not table.find(recipe.toppings, id) then
			table.insert(out, id)
		end
	end
	return out
end

-- Returns station name or nil (no order yet).
function Guide.nextStation(recipe: any?, order: any?, drink: any?): string?
	if not recipe or not order then
		return nil
	end
	local d = drink or { addins = {}, toppings = {} }
	if d.sealed then
		return "Counter"
	end
	if not d.cup or d.brewing then
		return "Brewer"
	end
	if recipe.tea and d.tea == nil then
		return "Brewer"
	end
	for _, id in recipe.addins do
		if not table.find(d.addins, id) then
			return "Mixins"
		end
	end
	for _, id in recipe.toppings do
		if not table.find(d.toppings, id) then
			return "Toppings"
		end
	end
	if d.ice ~= order.ice or d.sweet ~= order.sweet then
		return "IceSugar"
	end
	return "ShakeSeal"
end

return Guide
