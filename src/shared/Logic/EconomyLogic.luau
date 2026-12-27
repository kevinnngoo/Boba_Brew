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

export type Reward = {
	coins: number,
	xp: number,
	tip: number,
	bonus: number,
	mastery: number?, -- coins from the recipe's mastery tier
	streak: number?, -- coins from the perfect streak
	special: number?, -- coins from the daily special
}

-- Optional modifiers, all computed by the server.
export type RewardMods = {
	masteryTier: number?, -- 0..#Economy.Mastery for this recipe BEFORE this serve
	streak: number?, -- perfect streak INCLUDING this serve
	special: boolean?, -- this recipe is today's daily special
	staffTip: number?, -- extra tip on 2+ star drinks from hired staff
	cozyTip: number?, -- extra tip on 2+ star drinks from the café's Cozy rating
	favoriteTip: number?, -- extra tip on 2+ star drinks when the guest got their favourite (menu choice)
	xpBonus: number?, -- extra XP fraction (Focused menu)
	eventBonus: number?, -- extra share of base coins during an event (rush hour)
	guestBonus: number?, -- extra share of base coins for this guest (VIP)
	guestTip: number?, -- loyalty tip from a Regular on 2+ star drinks
}

-- Mastery tier index (0 = none) for a recipe served `made` times.
function EconomyLogic.masteryTier(Economy: any, made: number): number
	local tier = 0
	for i, t in Economy.Mastery or {} do
		if made >= t.made then
			tier = i
		end
	end
	return tier
end

-- Share of base coins added by a perfect streak of length `streak`.
function EconomyLogic.streakBonus(Economy: any, streak: number): number
	local s = Economy.Streak
	if not s or streak < s.from then
		return 0
	end
	return math.min((streak - s.from + 1) * s.perStep, s.max)
end

-- Deterministic daily special: same answer for the same UTC day and recipe set, on every server.
function EconomyLogic.dailySpecial(day: number, recipeIds: { string }): string?
	if #recipeIds == 0 then
		return nil
	end
	local ids = table.clone(recipeIds)
	table.sort(ids)
	-- Small integer hash so consecutive days don't walk the list in order.
	local h = (math.floor(day) * 2654435761) % 4294967296
	h = (h // 65536 + h) % 4294967296
	return ids[(h % #ids) + 1]
end

-- stars 1..3; upgrades = set of owned upgrade ids; isFirstDrink adds a one-time bonus.
function EconomyLogic.drinkReward(Economy: any, recipe: any, stars: number, largeCupOrder: boolean, upgrades: { [string]: boolean }, isFirstDrink: boolean, mods: RewardMods?): Reward
	if stars <= 0 then
		return { coins = 0, xp = 0, tip = 0, bonus = 0, mastery = 0, streak = 0, special = 0, event = 0, guest = 0 }
	end
	local m: RewardMods = mods or {}
	local mult = Economy.StarMultiplier[stars] or 1
	local base = recipe.baseReward * mult
	if largeCupOrder then
		base *= 1 + Economy.LargeCupBonus
	end
	local tip = 0
	if stars >= 2 and upgrades.tip_jar then
		tip = EconomyLogic.upgradeEffect(Economy, "tip_jar", "tip") or 0
	end
	if stars >= 2 then
		tip += (m.staffTip or 0) + (m.guestTip or 0) + (m.cozyTip or 0) + (m.favoriteTip or 0) -- Cashier, Regular's loyalty, Cozy rating, favourite drink
	end
	local event = math.floor(base * (m.eventBonus or 0) + 0.5)
	local guest = math.floor(base * (m.guestBonus or 0) + 0.5)
	local bonus = if isFirstDrink then Economy.FirstDrinkBonus else 0
	local tierDef = Economy.Mastery and Economy.Mastery[m.masteryTier or 0]
	local mastery = if tierDef then math.floor(base * tierDef.bonus + 0.5) else 0
	local streak = math.floor(base * EconomyLogic.streakBonus(Economy, m.streak or 0) + 0.5)
	local special = if m.special and Economy.DailySpecial then math.floor(base * Economy.DailySpecial.coinBonus + 0.5) else 0
	local coins = math.floor(base + 0.5) + tip + bonus + mastery + streak + special + event + guest
	local xp = Economy.XpPerDrinkBase + Economy.XpPerExtraStar * (stars - 1)
	if m.special and Economy.DailySpecial then
		xp = math.floor(xp * (1 + Economy.DailySpecial.xpBonus) + 0.5)
	end
	if m.xpBonus and m.xpBonus > 0 then
		xp = math.floor(xp * (1 + m.xpBonus) + 0.5)
	end
	return { coins = coins, xp = xp, tip = tip, bonus = bonus, mastery = mastery, streak = streak, special = special, event = event, guest = guest }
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
