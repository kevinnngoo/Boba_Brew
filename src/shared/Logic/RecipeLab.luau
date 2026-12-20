--!strict
-- Recipe Lab (0.6.0): look at the drink in your hands and tell the player what it is, using
-- the normal recipe catalog (no second recipe system). Pure, no Roblox APIs, never changes
-- the drink, so experimenting can't cost progress. Discovery itself is ShopSession's job
-- (same once-only reward as sealing a secret).
--
-- Result kinds:
--   "secret"     exact match for a hidden recipe you can discover now
--   "known"      a recipe you already know (learned or discovered)
--   "learnable"  a menu recipe you haven't learned: it is in the Recipe Book
--   "too_early"  matches a recipe above your level
--   "close"      not a recipe, but shares ingredients with a secret you haven't found
--   "nothing"    nothing in the catalog is near it
--   "empty"      no tea or mix-ins yet
local RecipeLab = {}

local function set(list: { string }?): { [string]: boolean }
	local s = {}
	for _, v in list or {} do
		s[v] = true
	end
	return s
end

local function count(s: { [string]: boolean }): number
	local n = 0
	for _ in s do
		n += 1
	end
	return n
end

-- Compare a recipe to a drink: shared ingredient count, total recipe ingredients, extras,
-- and which part is off first ("tea" | "addin" | "topping" | "extra" | nil).
function RecipeLab.compare(r: any, drink: any): (number, number, number, string?)
	local have = set(drink.addins)
	for _, t in drink.toppings or {} do
		have["t:" .. t] = true
	end
	local want = set(r.addins)
	for _, t in r.toppings or {} do
		want["t:" .. t] = true
	end
	local shared, total, extra = 0, count(want), 0
	for k in want do
		if have[k] then
			shared += 1
		end
	end
	for k in have do
		if not want[k] then
			extra += 1
		end
	end
	local teaOk = r.tea == drink.tea
	if r.tea then
		total += 1
		if teaOk then
			shared += 1
		end
	elseif drink.tea then
		extra += 1
	end
	local off: string? = nil
	if not teaOk then
		off = "tea"
	else
		for _, a in r.addins do
			if not have[a] then
				off = "addin"
				break
			end
		end
		if not off then
			for _, t in r.toppings or {} do
				if not have["t:" .. t] then
					off = "topping"
					break
				end
			end
		end
		if not off and extra > 0 then
			off = "extra"
		end
	end
	return shared, total, extra, off
end

RecipeLab.Nudges = {
	tea = "Try a different tea (or no tea at all).",
	addin = "It needs another mix-in.",
	topping = "Try a different topping.",
	extra = "Something in there doesn't belong.",
}

function RecipeLab.test(deps: any, drink: any, level: number, known: { [string]: any }): { [string]: any }
	if not drink.tea and #(drink.addins or {}) == 0 then
		return { kind = "empty" }
	end
	for _, r in deps.Recipes.List do
		local shared, total, extra = RecipeLab.compare(r, drink)
		if shared == total and extra == 0 then
			local e = known[r.id]
			if e and (e.learned or e.discovered) then
				return { kind = "known", recipeId = r.id }
			elseif r.unlockLevel > level then
				return { kind = "too_early", recipeId = r.id, level = r.unlockLevel }
			elseif r.hidden then
				return { kind = "secret", recipeId = r.id }
			end
			return { kind = "learnable", recipeId = r.id }
		end
	end
	-- Closest secret you could find right now (never names it or lists its ingredients).
	local best, bestScore, bestShared, bestTotal, bestOff = nil, 0, 0, 0, nil
	for _, r in deps.Recipes.List do
		local e = known[r.id]
		if r.hidden and r.unlockLevel <= level and not (e and e.discovered) then
			local shared, total, extra, off = RecipeLab.compare(r, drink)
			local score = shared / total - extra * 0.15
			if shared >= 2 and score > bestScore then
				best, bestScore, bestShared, bestTotal, bestOff = r, score, shared, total, off
			end
		end
	end
	if best then
		return { kind = "close", matched = bestShared, total = bestTotal, nudge = RecipeLab.Nudges[bestOff or "extra"], hint = best.hint }
	end
	return { kind = "nothing" }
end

return RecipeLab
