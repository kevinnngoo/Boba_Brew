--!strict
-- Server-authoritative per-player shop state: the active order, the drink being built, serving,
-- rewards, recipe discovery and purchases. Pure (no Roblox APIs) so it is fully unit-tested.
-- The Roblox-facing OrderService is a thin wrapper that adds remotes, ownership and distance checks.

local DrinkLogic = require(script.Parent.DrinkLogic)
local RecipeLab = require(script.Parent.RecipeLab)
local EconomyLogic = require(script.Parent.EconomyLogic)
local EmployeeLogic = require(script.Parent.EmployeeLogic)

local ShopSession = {}
ShopSession.__index = ShopSession

export type ServeResult = {
	ok: boolean,
	err: string?,
	accepted: boolean?,
	evaluation: DrinkLogic.Evaluation?,
	coins: number?,
	xp: number?,
	tip: number?,
	bonus: number?,
	recipeId: string?,
	leveledUp: boolean?,
	level: number?,
	firstServe: boolean?,
	streak: number?, -- perfect streak after this serve
	special: boolean?, -- this was today's daily special
	masteryCoins: number?, -- bonus coins from the recipe's mastery tier
	streakCoins: number?,
	specialCoins: number?,
	eventCoins: number?, -- rush hour bonus
	guestCoins: number?, -- VIP bonus
	masteryUp: number?, -- new mastery tier index reached by this serve
	masteryReward: number?,
	collection: string?, -- recipe tier completed by this serve
	collectionReward: number?,
	seconds: number?, -- order start → serve
	newBest: boolean?, -- fastest accurate serve of this recipe so far
}

function ShopSession.new(deps: DrinkLogic.Deps, data: { [string]: any })
	local self = setmetatable({
		deps = deps,
		data = data,
		drink = DrinkLogic.newDrink(),
		order = nil :: DrinkLogic.Order?,
		orderStartedAt = nil :: number?,
		nextOrderId = 1,
		streak = 0, -- consecutive perfect serves this session
	}, ShopSession)
	-- Starter recipes are always known.
	for _, id in deps.Recipes.StarterIds do
		self:_recipeEntry(id).learned = true
	end
	return self
end

function ShopSession._recipeEntry(self: any, id: string)
	local e = self.data.recipes[id]
	if not e then
		e = { learned = false, discovered = false, made = 0, best = 0 }
		self.data.recipes[id] = e
	end
	e.perfect = e.perfect or 0
	return e
end

function ShopSession.level(self: any): number
	return EconomyLogic.levelForXp(self.deps.Economy, self.data.xp)
end

-- Recipes customers may order: learned (or discovered secret) and level reached.
function ShopSession.availableRecipes(self: any): { string }
	local out = {}
	local lvl = self:level()
	for _, r in self.deps.Recipes.List do
		local e = self.data.recipes[r.id]
		local known = e and (e.learned or e.discovered)
		if known and r.unlockLevel <= lvl then
			table.insert(out, r.id)
		end
	end
	return out
end

-- 0.7.2 Menu choice. Customers order only from the menu: available drinks minus the ones the player
-- took off (data.menu.off). New drinks start ON. Never empty: falls back to everything available.
function ShopSession.menuRecipes(self: any): { string }
	local avail = self:availableRecipes()
	local off = self.data.menu and self.data.menu.off
	if not off then
		return avail
	end
	local out = {}
	for _, id in avail do
		if not off[id] then
			table.insert(out, id)
		end
	end
	return if #out > 0 then out else avail
end

-- Minimum menu size right now (Menu.Min, or every drink known if fewer).
function ShopSession.menuMin(self: any): number
	local M = self.deps.Menu
	return math.min(if M then M.Min else 3, #self:availableRecipes())
end

-- Turn a drink on/off the menu. Returns ok, err ("unknown" | "min" ).
function ShopSession.setOnMenu(self: any, recipeId: string, on: boolean): (boolean, string?)
	if not table.find(self:availableRecipes(), recipeId) then
		return false, "unknown"
	end
	self.data.menu = self.data.menu or { off = {} }
	local off = self.data.menu.off
	if on then
		off[recipeId] = nil
		return true, nil
	end
	if off[recipeId] then
		return true, nil
	end
	if #self:menuRecipes() - 1 < self:menuMin() then
		return false, "min"
	end
	off[recipeId] = true
	return true, nil
end

-- { size, focused, known } for the UI and rewards. Focused = small menu while knowing more drinks.
function ShopSession.menuInfo(self: any): { size: number, known: number, focused: boolean }
	local M = self.deps.Menu
	local size, known = #self:menuRecipes(), #self:availableRecipes()
	return { size = size, known = known, focused = M ~= nil and size <= M.FocusMax and known > size }
end

-- Today's daily special for this shop. Picked once per UTC `day` from the recipes the player can
-- make (never secret ones) and saved, so learning a new recipe mid-day doesn't change it.
function ShopSession.dailySpecial(self: any, day: number): string?
	local sp = self.data.special
	if typeof(sp) ~= "table" then
		sp = { day = -1, id = "" }
		self.data.special = sp
	end
	local pool = {}
	for _, id in self:menuRecipes() do
		if not self.deps.Recipes.ById[id].hidden then
			table.insert(pool, id)
		end
	end
	if sp.day == day and table.find(pool, sp.id) then
		return sp.id
	end
	local pick = EconomyLogic.dailySpecial(day, pool)
	sp.day = day
	sp.id = pick or ""
	return pick
end

-- `special` (optional) = today's special recipe id; customers order it more often.
function ShopSession.newOrder(self: any, rand: () -> number, favorites: { string }, forcedRecipe: string?, now: number?, special: string?)
	local id = self.nextOrderId
	self.nextOrderId += 1
	local order
	if forcedRecipe then
		order = { id = id, recipeId = forcedRecipe, cup = "cup_regular", ice = "regular", sweet = "regular" }
	else
		local favs = favorites
		local ds = self.deps.Economy.DailySpecial
		if special and ds then
			favs = table.clone(favorites)
			for _ = 1, ds.orderWeight do
				table.insert(favs, special) -- each copy counts as one more "favorite"
			end
		end
		order = DrinkLogic.makeOrder(self.deps, id, rand, self:menuRecipes(), favs, self:level())
	end
	self.order = order
	self.orderStartedAt = now
	return order
end

function ShopSession.clearOrder(self: any)
	self.order = nil
end

-- Apply a preparation action. Returns ok, err, and an optional discovery recipe id (on seal).
function ShopSession.act(self: any, action: string, arg: any, now: number): (boolean, string?, string?)
	local ok, err = DrinkLogic.apply(self.deps, self.drink, action, arg, { level = self:level(), now = now })
	if not ok then
		return false, err
	end
	if action == "seal" then
		local match = DrinkLogic.matchRecipe(self.deps, self.drink)
		if match and self:_discover(match) then
			return true, nil, match.id
		end
	end
	return true
end

-- Mark a secret recipe discovered and pay its reward. Only ever once per recipe.
function ShopSession._discover(self: any, r: any): boolean
	if not r.hidden or r.unlockLevel > self:level() then
		return false
	end
	local e = self:_recipeEntry(r.id)
	if e.discovered then
		return false
	end
	e.discovered = true
	self.data.coins += r.discoveryReward or 0
	return true
end

-- Recipe Lab: what is the drink in your hands? Never changes the drink. A secret match is
-- discovered right here (same once-only reward as sealing it). Returns the RecipeLab result.
function ShopSession.labTest(self: any): { [string]: any }
	local res = RecipeLab.test(self.deps, self.drink, self:level(), self.data.recipes)
	if res.kind == "secret" then
		local r = self.deps.Recipes.ById[res.recipeId]
		res.discovered = self:_discover(r)
		res.coins = if res.discovered then r.discoveryReward or 0 else 0
	end
	return res
end

-- Serve the sealed drink to the active order. The drink is ALWAYS consumed (so it can never be
-- served twice); the order is consumed only when accepted. Rewards are computed here, never by clients.
-- now (optional) = clock for service time; special (optional) = today's special recipe id.
-- extra (optional, 0.7.0) = { eventBonus?, guestBonus?, guestTip? } from rush hour / the guest.
function ShopSession.serve(self: any, now: number?, special: string?, extra: { [string]: number }?): ServeResult
	local order = self.order
	if order == nil then
		return { ok = false, err = "no_order" }
	end
	if not self.drink.sealed then
		return { ok = false, err = "not_sealed" }
	end
	local deps = self.deps
	local drink = self.drink
	self.drink = DrinkLogic.newDrink() -- consume first: idempotent against double-submits

	local ev = DrinkLogic.evaluate(deps, drink, order)
	if not ev.accepted then
		self.data.stats.remakes += 1
		self.streak = 0
		return { ok = true, accepted = false, evaluation = ev, recipeId = order.recipeId, streak = 0 }
	end

	self.order = nil
	local Economy = deps.Economy
	local recipe = deps.Recipes.ById[order.recipeId]
	local entry = self:_recipeEntry(order.recipeId)
	local firstServe = (self.data.stats.served or 0) == 0
	self.streak = if ev.perfect then self.streak + 1 else 0
	local isSpecial = special ~= nil and special == order.recipeId and not firstServe
	local tierBefore = EconomyLogic.masteryTier(Economy, entry.made)
	local reward = EconomyLogic.drinkReward(Economy, recipe, ev.stars, order.cup == "cup_large", self.data.upgrades, firstServe, {
		masteryTier = tierBefore,
		streak = self.streak,
		special = isSpecial,
		staffTip = self:staffPerk("tip"),
		eventBonus = extra and extra.eventBonus,
		guestBonus = extra and extra.guestBonus,
		guestTip = extra and extra.guestTip,
		cozyTip = extra and extra.cozyTip,
		favoriteTip = if order.favorite and self.deps.Menu then self.deps.Menu.FavoriteTip else nil,
		xpBonus = if self.deps.Menu and self:menuInfo().focused then self.deps.Menu.FocusXpBonus else nil,
	})
	local before = self:level()
	self.data.coins += reward.coins
	self.data.xp += reward.xp
	self.data.stats.served += 1
	if ev.perfect then
		self.data.stats.perfect += 1
		self.data.reputation += 1 + EconomyLogic.totalEffect(Economy, self.data.upgrades, "reputation")
		entry.perfect += 1
	end
	entry.made += 1
	entry.best = math.max(entry.best, ev.stars)

	-- Mastery tier-up: one-time coins.
	local tierAfter = EconomyLogic.masteryTier(Economy, entry.made)
	local masteryUp, masteryReward = nil, nil
	if tierAfter > tierBefore and Economy.Mastery then
		masteryUp = tierAfter
		masteryReward = Economy.Mastery[tierAfter].reward
		self.data.coins += masteryReward
	end

	-- Personal best service time (only for 2+ star drinks so rushing a wrong drink never counts).
	local seconds, newBest = nil, nil
	if now and self.orderStartedAt and ev.stars >= 2 then
		seconds = math.max(0, math.floor((now - self.orderStartedAt) * 10 + 0.5) / 10)
		if entry.bestTime == nil or seconds < entry.bestTime then
			newBest = entry.bestTime ~= nil -- the first time isn't a "new" best
			entry.bestTime = seconds
		end
	end
	self.orderStartedAt = nil

	-- Collection: every recipe in this book section served at least once.
	local collection, collectionReward = nil, nil
	local col = Economy.Collections and Economy.Collections[recipe.tier]
	self.data.collections = self.data.collections or {}
	if col and not self.data.collections[recipe.tier] then
		local complete = true
		for _, r in deps.Recipes.List do
			if r.tier == recipe.tier then
				local e = self.data.recipes[r.id]
				if not e or (e.made or 0) < 1 then
					complete = false
					break
				end
			end
		end
		if complete then
			self.data.collections[recipe.tier] = true
			self.data.coins += col.reward
			collection, collectionReward = recipe.tier, col.reward
		end
	end

	local after = self:level()
	return {
		ok = true,
		accepted = true,
		evaluation = ev,
		coins = reward.coins,
		xp = reward.xp,
		tip = reward.tip,
		bonus = reward.bonus,
		recipeId = order.recipeId,
		leveledUp = after > before,
		level = after,
		firstServe = firstServe,
		streak = self.streak,
		special = isSpecial,
		masteryCoins = reward.mastery,
		streakCoins = reward.streak,
		specialCoins = reward.special,
		eventCoins = reward.event,
		guestCoins = reward.guest,
		masteryUp = masteryUp,
		masteryReward = masteryReward,
		collection = collection,
		collectionReward = collectionReward,
		seconds = seconds,
		newBest = newBest,
	}
end

function ShopSession.buyUpgrade(self: any, id: any): (boolean, string?)
	if typeof(id) ~= "string" then
		return false, "bad_arg"
	end
	local u = EconomyLogic.findUpgrade(self.deps.Economy, id)
	if not u then
		return false, "unknown"
	end
	local ok, err = EconomyLogic.canBuy(self.data.coins, self:level(), u.cost, u.unlockLevel, self.data.upgrades[id] == true)
	if not ok then
		return false, err
	end
	self.data.coins -= u.cost
	self.data.upgrades[id] = true
	return true
end

function ShopSession.learnRecipe(self: any, id: any): (boolean, string?)
	if typeof(id) ~= "string" then
		return false, "bad_arg"
	end
	local r = self.deps.Recipes.ById[id]
	if not r or r.hidden then
		return false, "unknown"
	end
	local e = self:_recipeEntry(id)
	local ok, err = EconomyLogic.canBuy(self.data.coins, self:level(), r.unlockCost, r.unlockLevel, e.learned)
	if not ok then
		return false, err
	end
	self.data.coins -= r.unlockCost
	e.learned = true
	return true
end

-- Shop themes: buy once (coins), then equip freely. Returns ok, err, action ("bought"|"equipped").
function ShopSession.theme(self: any, id: any): (boolean, string?, string?)
	local Themes = self.deps.Themes
	if typeof(id) ~= "string" or not Themes then
		return false, "bad_arg"
	end
	local t = Themes.ById[id]
	if not t then
		return false, "unknown"
	end
	local cos = self.data.cosmetics
	local owned = t.cost == 0 or cos.owned[id] == true
	if not owned then
		local ok, err = EconomyLogic.canBuy(self.data.coins, self:level(), t.cost, t.unlockLevel, false)
		if not ok then
			return false, err
		end
		self.data.coins -= t.cost
		cos.owned[id] = true
		cos.equipped.theme = id
		return true, nil, "bought"
	end
	cos.equipped.theme = id
	return true, nil, "equipped"
end

-- Expand to the next shop tier (one step at a time).
function ShopSession.expand(self: any): (boolean, string?)
	local tiers = self.deps.Economy.ShopTiers
	local nextTier = tiers[self.data.shopTier + 1]
	if not nextTier then
		return false, "max"
	end
	local ok, err = EconomyLogic.canBuy(self.data.coins, self:level(), nextTier.cost, nextTier.unlockLevel, false)
	if not ok then
		return false, err
	end
	self.data.coins -= nextTier.cost
	self.data.shopTier = nextTier.tier
	return true
end

-- ------------------------------------------------------------------ staff (0.7.0)
-- A numeric effect from staff who are hired AND working in the current tier.
function ShopSession.staffPerk(self: any, key: string): number
	local E = self.deps.Employees
	if not E then
		return 0
	end
	local working = {}
	for _, e in E.List do
		if EmployeeLogic.isWorking(E, self.data, e.id) then
			working[e.id] = true
		end
	end
	return EmployeeLogic.effect(E, working, key)
end

-- Upgrades + working staff, e.g. "patience".
function ShopSession.perk(self: any, key: string): number
	return EconomyLogic.totalEffect(self.deps.Economy, self.data.upgrades, key) + self:staffPerk(key)
end

function ShopSession.hire(self: any, id: any): (boolean, string?)
	return EmployeeLogic.hire(self.deps.Employees, self.data, self:level(), id)
end

function ShopSession.isWorking(self: any, id: string): boolean
	return self.deps.Employees ~= nil and EmployeeLogic.isWorking(self.deps.Employees, self.data, id)
end

-- Junior Barista: an order for the next guest in line. Starter recipes only; separate from the
-- player's own order (negative ids so they never collide).
function ShopSession.helperOrder(self: any, rand: () -> number): DrinkLogic.Order
	self.nextHelperId = (self.nextHelperId or 0) - 1
	return DrinkLogic.makeOrder(self.deps, self.nextHelperId, rand, EmployeeLogic.helperPool(self.deps.Recipes), {}, self:level())
end

-- Pay for a helper-made drink: a share of 2-star coins. No XP, mastery, streak or served stats.
function ShopSession.helperServe(self: any, order: any): number
	local recipe = self.deps.Recipes.ById[order.recipeId]
	if not recipe or not self:isWorking("junior_barista") then
		return 0
	end
	local coins = EmployeeLogic.helperCoins(self.deps.Employees.Helper, self.deps.Economy, recipe)
	self.data.coins += coins
	self.data.stats.helped = (self.data.stats.helped or 0) + 1
	return coins
end

-- Count a staff member's work (for the staff card and future mastery). Only while they're working.
function ShopSession.staffWorked(self: any, id: string): number
	if not self:isWorking(id) then
		return 0
	end
	self.data.staffWork = self.data.staffWork or {}
	self.data.staffWork[id] = (self.data.staffWork[id] or 0) + 1
	return self.data.staffWork[id]
end

-- A seated guest finished their drink; a working Server collects the tip.
function ShopSession.seatTip(self: any): number
	local coins = self:staffPerk("seatTip")
	if coins > 0 then
		self.data.coins += coins
		self.data.stats.seatTips = (self.data.stats.seatTips or 0) + coins
	end
	return coins
end

function ShopSession.queueSize(self: any): number
	local t = self.deps.Economy.ShopTiers[self.data.shopTier]
	return t and t.queue or 1
end

return ShopSession
