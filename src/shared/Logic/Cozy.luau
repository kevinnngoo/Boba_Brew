--!strict
-- Pure Cozy rating rules (no Roblox APIs). Inputs: Config/Cozy, Config/Furniture, the saved
-- furniture.placed list, the saved finish table and the equipped shop theme id.
local CozyLogic = {}

export type Result = {
	score: number,
	level: number, -- 0 = Plain .. #Levels-1
	name: string,
	icon: string,
	nextAt: number?,
	tip: number,
	patience: number,
	categories: { [string]: number }, -- scoring pieces per category
	set: { theme: string, pieces: number }?,
	top: string?, -- the category with the most scoring pieces ("set" when a theme set counts)
	hint: { kind: string, id: string?, points: number }?,
}

function CozyLogic.compute(Cozy: any, Furniture: any, placed: { any }?, finish: { [string]: string }?, themeId: string?, defaultTheme: string?, cupId: string?): Result
	local copies: { [string]: number } = {}
	local cats: { [string]: number } = {}
	local themes: { [string]: number } = {}
	local score = 0
	for _, p in placed or {} do
		local item = typeof(p) == "table" and Furniture.ById[p.id]
		if item then
			local cap = Cozy.CopiesCount[item.category] or Cozy.CopiesCount.default
			copies[item.id] = (copies[item.id] or 0) + 1
			if copies[item.id] <= cap then
				score += Cozy.CategoryPoints[item.category] or 0
				cats[item.category] = (cats[item.category] or 0) + 1
			end
			if copies[item.id] == 1 then
				themes[item.theme] = (themes[item.theme] or 0) + 1 -- a set needs different pieces of one theme
			end
		end
	end
	local variety = 0
	for _ in cats do
		variety += 1
	end
	score += variety * Cozy.VarietyPoints
	-- Best matching set.
	local bestTheme, bestN = nil, 0
	for th, n in themes do
		if n > bestN or (n == bestN and bestTheme and th < bestTheme) then
			bestTheme, bestN = th, n
		end
	end
	local setPts = 0
	for _, s in Cozy.Sets do
		if bestN >= s.pieces then
			setPts = math.max(setPts, s.points)
		end
	end
	score += setPts
	local finishes = 0
	for _, kind in Cozy.FinishKinds do
		local v = finish and finish[kind]
		if v and v ~= "theme" and Furniture.FinishById[kind] and Furniture.FinishById[kind][v] then
			finishes += 1
		end
	end
	score += finishes * Cozy.FinishPoints
	local themed = themeId ~= nil and themeId ~= (defaultTheme or "classic")
	if themed then
		score += Cozy.ThemePoints
	end
	local cupped = cupId ~= nil and cupId ~= "plain" and (Cozy.CupPoints or 0) > 0
	if cupped then
		score += Cozy.CupPoints
	end

	local level = 0
	for i, l in Cozy.Levels do
		if score >= l.at then
			level = i - 1
		end
	end
	local def = Cozy.Levels[level + 1]
	local nxt = Cozy.Levels[level + 2]

	local top, topN = nil, 0
	for c, n in cats do
		if n > topN or (n == topN and top and c < top) then
			top, topN = c, n
		end
	end
	if setPts > 0 then
		top = "set"
	end

	-- One suggestion for the biggest easy gain.
	local hint = nil
	local bestCat, bestPts = nil, -1
	for _, c in Furniture.Categories do
		if not cats[c.id] then
			local pts = (Cozy.CategoryPoints[c.id] or 0) + Cozy.VarietyPoints
			if pts > bestPts then
				bestCat, bestPts = c.id, pts
			end
		end
	end
	if bestCat then
		hint = { kind = "category", id = bestCat, points = bestPts }
	end
	if not hint or bestPts < Cozy.FinishPoints then
		for _, kind in Cozy.FinishKinds do
			local v = finish and finish[kind]
			if not v or v == "theme" then
				hint = { kind = "finish", id = kind, points = Cozy.FinishPoints }
				break
			end
		end
	end
	if not hint and not cupped and (Cozy.CupPoints or 0) > 0 then
		hint = { kind = "cup", points = Cozy.CupPoints }
	end
	-- A set is close: say so instead (it's worth more than one piece).
	for _, s in Cozy.Sets do
		if bestTheme and bestN < s.pieces and s.pieces - bestN <= 2 and s.points > setPts then
			hint = { kind = "set", id = bestTheme, points = s.points - setPts, need = s.pieces - bestN } :: any
			break
		end
	end
	if not hint and not themed then
		hint = { kind = "theme", points = Cozy.ThemePoints }
	end
	if not hint then
		hint = { kind = "more", points = 0 } -- every category placed: more pieces (up to the copy limit) still count
	end

	return {
		score = score,
		level = level,
		name = def.name,
		icon = def.icon,
		nextAt = nxt and nxt.at,
		tip = level * Cozy.TipPerLevel,
		patience = level * Cozy.PatiencePerLevel,
		categories = cats,
		set = if bestTheme and setPts > 0 then { theme = bestTheme, pieces = bestN } else nil,
		top = top,
		hint = hint,
	}
end

-- What a seated guest says about the café (nil = says nothing this time).
function CozyLogic.remark(Cozy: any, r: Result, rand: () -> number): string?
	if rand() >= Cozy.RemarkChance then
		return nil
	end
	local lines = Cozy.Remarks[if r.level == 0 then "plain" else (r.top or "plain")]
	if not lines or #lines == 0 then
		return nil
	end
	return lines[math.clamp(math.floor(rand() * #lines) + 1, 1, #lines)]
end

return CozyLogic
