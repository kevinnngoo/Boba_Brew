--!strict
-- Staff rules (hiring, perks, the Junior Barista helper). Pure: config is passed in, no Roblox APIs.
local EconomyLogic = require(script.Parent.EconomyLogic)

local EmployeeLogic = {}

function EmployeeLogic.find(E: any, id: any): any?
	if not E or typeof(id) ~= "string" then
		return nil
	end
	for _, e in E.List do
		if e.id == id then
			return e
		end
	end
	return nil
end

-- Sum a numeric effect over hired staff. hired = { [id] = true }.
function EmployeeLogic.effect(E: any, hired: any, key: string): number
	if not E or typeof(hired) ~= "table" then
		return 0
	end
	local sum = 0
	for _, e in E.List do
		if hired[e.id] == true and typeof(e.effect[key]) == "number" then
			sum += e.effect[key]
		end
	end
	return sum
end

-- Why a staff member can't be hired yet (or "ok"). Order matters for the UI: owned, tier, level, coins.
function EmployeeLogic.canHire(E: any, data: any, level: number, id: any): (boolean, string?)
	local e = EmployeeLogic.find(E, id)
	if not e then
		return false, if typeof(id) == "string" then "unknown" else "bad_arg"
	end
	local hired = data.employees or {}
	if hired[e.id] == true then
		return false, "owned"
	end
	if (data.shopTier or 1) < e.tier then
		return false, "tier"
	end
	return EconomyLogic.canBuy(data.coins, level, e.cost, e.unlockLevel, false)
end

function EmployeeLogic.hire(E: any, data: any, level: number, id: any): (boolean, string?)
	local ok, err = EmployeeLogic.canHire(E, data, level, id)
	if not ok then
		return false, err
	end
	local e = EmployeeLogic.find(E, id) :: any
	data.employees = data.employees or {}
	data.coins -= e.cost
	data.employees[e.id] = true
	return true
end

-- Staff only work in a shop tier that has room for them (a saved hire never disappears).
function EmployeeLogic.isWorking(E: any, data: any, id: string): boolean
	local e = EmployeeLogic.find(E, id)
	return e ~= nil and typeof(data.employees) == "table" and data.employees[id] == true and (data.shopTier or 1) >= e.tier
end

-- Anti-AFK: the helper only works while the owner made a drink action within activeWindow seconds.
function EmployeeLogic.ownerActive(H: any, now: number, lastActive: number?): boolean
	return lastActive ~= nil and now - lastActive >= 0 and now - lastActive <= H.activeWindow
end

-- What the helper can make: starter recipes only.
function EmployeeLogic.helperPool(Recipes: any): { string }
	return table.clone(Recipes.StarterIds)
end

function EmployeeLogic.helperCoins(H: any, Economy: any, recipe: any): number
	local mult = Economy.StarMultiplier[H.stars] or 1
	return math.max(1, math.floor(recipe.baseReward * mult * H.coinShare + 0.5))
end

-- A finished cup for the helper's order (what the customer carries away). Shape = DrinkLogic.snapshot.
function EmployeeLogic.drinkFor(recipe: any, order: any): { [string]: any }
	return {
		cup = order.cup,
		tea = recipe.tea,
		addins = table.clone(recipe.addins),
		toppings = table.clone(recipe.toppings),
		ice = order.ice,
		sweet = order.sweet,
		shaken = true,
		sealed = true,
	}
end

return EmployeeLogic
