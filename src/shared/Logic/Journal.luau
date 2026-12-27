--!strict
-- Customer journal + familiarity + guest picking. Pure: configs are passed in.
-- data.journal[customerId] = { met = n, served = n, level = 0..#Levels }  (level 0 = never met)
-- Rewards are granted exactly once, when `level` rises, so replays/duplicate serves can't repeat them.
local Journal = {}

function Journal.find(Customers: any, id: any): any?
	if typeof(id) ~= "string" then
		return nil
	end
	for _, c in Customers do
		if c.id == id then
			return c
		end
	end
	return nil
end

function Journal.entry(data: any, id: string): { met: number, served: number, level: number }
	data.journal = data.journal or {}
	local e = data.journal[id]
	if typeof(e) ~= "table" then
		e = { met = 0, served = 0, level = 0 }
		data.journal[id] = e
	end
	return e
end

-- Highest level whose threshold `served` meets (only once met).
function Journal.levelFor(J: any, met: number, served: number): number
	if met <= 0 then
		return 0
	end
	local lvl = 1
	for i, l in J.Levels do
		if served >= l.served then
			lvl = i
		end
	end
	return lvl
end

function Journal.isRegular(J: any, data: any, id: string): boolean
	local e = data.journal and data.journal[id]
	return typeof(e) == "table" and (e.level or 0) >= J.Regular.level
end

-- Apply the rewards for reaching `lvl` with customer `c`. deps = { Furniture?, Recipes? }.
local function grant(J: any, deps: any, data: any, c: any, lvl: number): { [string]: any }
	local L = J.Levels[lvl]
	local r: { [string]: any } = { level = lvl, levelName = L.name, customerId = c.id, name = c.name, coins = 0 }
	if L.coins then
		data.coins += L.coins
		r.coins += L.coins
	end
	if L.gift and c.gift then
		local g = c.gift
		if g.furniture and deps.Furniture and deps.Furniture.ById[g.furniture] then
			data.furniture = data.furniture or { owned = {}, placed = {} }
			local owned = data.furniture.owned
			local have = owned[g.furniture] or 0
			if have < deps.Furniture.MaxOwnedEach then
				owned[g.furniture] = have + 1
				r.furniture = g.furniture
			else
				data.coins += J.GiftFallbackCoins
				r.coins += J.GiftFallbackCoins
			end
		elseif g.hint and deps.Recipes and deps.Recipes.ById[g.hint] then
			data.hints = data.hints or {}
			data.hints[g.hint] = true
			r.hint = g.hint
		elseif g.coins then
			data.coins += g.coins
			r.coins += g.coins
		end
	end
	if L.title and c.title then
		data.titles = data.titles or {}
		data.titles[c.title] = true
		r.title = c.title
	end
	if L.photo then
		data.photos = data.photos or {}
		data.photos[c.id] = true
		r.photo = true
	end
	if L.cup and deps.Cups then
		for _, d in deps.Cups.Designs do
			if d.from == c.id then
				data.cups = data.cups or { owned = { plain = true }, equipped = "plain" }
				data.cups.owned[d.id] = true
				r.cup = d.id
			end
		end
	end
	return r
end

local function advance(J: any, deps: any, data: any, c: any, e: any): { { [string]: any } }
	local out = {}
	local target = Journal.levelFor(J, e.met, e.served)
	while (e.level or 0) < target do
		e.level = (e.level or 0) + 1
		table.insert(out, grant(J, deps, data, c, e.level))
	end
	return out
end

-- A guest arrived at the counter. Returns level-ups (first meeting = level 1 "New face").
function Journal.meet(Customers: any, J: any, deps: any, data: any, id: any): { { [string]: any } }
	local c = Journal.find(Customers, id)
	if not c then
		return {}
	end
	local e = Journal.entry(data, c.id)
	e.met += 1
	return advance(J, deps, data, c, e)
end

-- A guest received an accepted drink. Returns level-ups with their rewards.
function Journal.serve(Customers: any, J: any, deps: any, data: any, id: any): { { [string]: any } }
	local c = Journal.find(Customers, id)
	if not c then
		return {}
	end
	local e = Journal.entry(data, c.id)
	if e.met <= 0 then
		e.met = 1 -- served without a recorded meeting (e.g. old save mid-visit)
	end
	e.served += 1
	return advance(J, deps, data, c, e)
end

-- Per-guest reward modifiers for a serve: VIP bonus share and a Regular's loyalty tip.
function Journal.mods(J: any, data: any, c: any?): { guestBonus: number, guestTip: number }
	if not c then
		return { guestBonus = 0, guestTip = 0 }
	end
	return {
		guestBonus = c.vipBonus or 0,
		guestTip = if Journal.isRegular(J, data, c.id) then J.Regular.loyaltyTip else 0,
	}
end

-- Favorites list for an order, boosted for Regulars ("the usual").
function Journal.favorites(J: any, data: any, c: any): { string }
	local favs = table.clone(c.favorites)
	if Journal.isRegular(J, data, c.id) then
		for _ = 1, J.Regular.favoriteWeight do
			for _, f in c.favorites do
				table.insert(favs, f)
			end
		end
	end
	return favs
end

-- Pick the next guest: not someone already in the shop, level-gated, weighted by rarity.
function Journal.pick(Customers: any, J: any, present: { [string]: boolean }, level: number, rand: () -> number): any
	local pool, total = {}, 0
	for _, c in Customers do
		if not present[c.id] and level >= (c.minLevel or 1) then
			local w = J.Rarity[c.rarity or "common"] or 1
			table.insert(pool, { c = c, w = w })
			total += w
		end
	end
	if #pool == 0 then
		for _, c in Customers do
			if (c.rarity or "common") == "common" then
				table.insert(pool, { c = c, w = 1 })
				total += 1
			end
		end
	end
	local x = rand() * total
	for _, p in pool do
		x -= p.w
		if x < 0 then
			return p.c
		end
	end
	return pool[#pool].c
end

-- Short text for the next familiarity reward (journal UI). nil at max level.
-- deps = { Furniture?, Recipes? } to name gifts.
function Journal.nextReward(J: any, deps: any, c: any, level: number): string?
	local L = J.Levels[level + 1]
	if not L then
		return nil
	end
	local parts = {}
	if L.coins then
		table.insert(parts, "+" .. L.coins .. " 🪙")
	end
	if L.gift and c.gift then
		if c.gift.furniture then
			local f = deps.Furniture and deps.Furniture.ById[c.gift.furniture]
			table.insert(parts, "gift: " .. (if f then f.name else "furniture"))
		elseif c.gift.hint then
			table.insert(parts, "a secret recipe tip")
		end
	end
	if L.title and c.title then
		table.insert(parts, "title \"" .. c.title .. "\"")
	end
	if L.photo then
		table.insert(parts, "a photo")
	end
	if L.cup and deps.Cups then
		for _, d in deps.Cups.Designs do
			if d.from == c.id then
				table.insert(parts, "cup design: " .. d.name)
			end
		end
	end
	if level == 0 then
		return "Meet them to unlock their portrait"
	end
	local left = L.served
	return string.format("%s at %d served: %s", L.name, left, if #parts > 0 then table.concat(parts, ", ") else "a new portrait frame")
end

-- Save sanitizing lives in DataSchema.sanitize (shape only; unknown ids are harmless).

return Journal
