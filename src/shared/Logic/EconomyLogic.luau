--!strict
-- Pure economy math: levels, rewards, purchase eligibility. Numbers come from Config/Economy.
local EconomyLogic = {}

function EconomyLogic.levelForXp(Economy: any, xp: number): number
	local level = 1
	for i, need in Economy.LevelXp do
		if xp >= need then
			level = i + 1
		else
			break
		end
	end
	return level
end

-- Returns (xpIntoLevel, xpNeededForNext) for progress bars; needed = 0 at max level.
function EconomyLogic.levelProgress(Economy: any, xp: number): (number, number)
	local level = EconomyLogic.levelForXp(Economy, xp)
	local prev = if level >= 2 then Economy.LevelXp[level - 1] else 0
	local nextNeed = Economy.LevelXp[level]
	if nextNeed == nil then
		return xp - prev, 0
	end
	return xp - prev, nextNeed - prev
end

export type Reward = { coins: number, xp: number, tip: number, bonus: number }

-- stars 1..3; upgrades = set of owned upgrade ids; isFirstDrink adds a one-time bonus.
function EconomyLogic.drinkReward(Economy: any, recipe: any, stars: number, largeCupOrder: boolean, upgrades: { [string]: boolean }, isFirstDrink: boolean): Reward
	if stars <= 0 then
		return { coins = 0, xp = 0, tip = 0, bonus = 0 }
	end
	local mult = Economy.StarMultiplier[stars] or 1
	local base = recipe.baseReward * mult
	if largeCupOrder then
		base *= 1 + Economy.LargeCupBonus
	end
	local tip = 0
	if stars >= 2 and upgrades.tip_jar then
		tip = EconomyLogic.upgradeEffect(Economy, "tip_jar", "tip") or 0
	end
	local bonus = if isFirstDrink then Economy.FirstDrinkBonus else 0
	local coins = math.floor(base + 0.5) + tip + bonus
	local xp = Economy.XpPerDrinkBase + Economy.XpPerExtraStar * (stars - 1)
	return { coins = coins, xp = xp, tip = tip, bonus = bonus }
end

function EconomyLogic.findUpgrade(Economy: any, id: string): any?
	for _, u in Economy.Upgrades do
		if u.id == id then
			return u
		end
	end
	return nil
end

function EconomyLogic.upgradeEffect(Economy: any, id: string, key: string): any
	local u = EconomyLogic.findUpgrade(Economy, id)
	return u and u.effect[key]
end

-- Sum a numeric effect over all owned upgrades.
function EconomyLogic.totalEffect(Economy: any, owned: { [string]: boolean }, key: string): number
	local sum = 0
	for _, u in Economy.Upgrades do
		if owned[u.id] and typeof(u.effect[key]) == "number" then
			sum += u.effect[key]
		end
	end
	return sum
end

-- Generic purchase check used for upgrades and recipe learning.
function EconomyLogic.canBuy(coins: number, level: number, cost: number, unlockLevel: number, alreadyOwned: boolean): (boolean, string?)
	if alreadyOwned then
		return false, "owned"
	end
	if level < unlockLevel then
		return false, "level"
	end
	if coins < cost then
		return false, "coins"
	end
	return true
end

return EconomyLogic
