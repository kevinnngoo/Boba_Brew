--!strict
-- 0.7.2 Cup designs: a sleeve wrapped around every cup you make (held, served, carried by guests and
-- shown in previews). Bought with coins in Decorate > Cups, or gifted by a Best Friend in the journal.
-- Cosmetic, plus a little Cozy (Config/Cozy CupPoints). Patterns are built from a few small parts.
export type Design = {
	id: string,
	name: string,
	sleeve: string?, -- nil = no sleeve (the classic clear cup)
	accent: string?,
	pattern: string?, -- "band" | "dots" | "stripes" | "stars" | "hearts"
	price: number?,
	level: number?,
	from: string?, -- journal gift: customer id (Best Friends)
}

local Designs: { Design } = {
	{ id = "plain", name = "Classic Clear", price = 0, level = 1 },
	{ id = "kraft", name = "Kraft Sleeve", sleeve = "#C9A57B", accent = "#8E6A4C", pattern = "band", price = 60, level = 1 },
	{ id = "strawberry_dots", name = "Strawberry Dots", sleeve = "#F4B8C8", accent = "#FFFFFF", pattern = "dots", price = 120, level = 2 },
	{ id = "matcha_stripes", name = "Matcha Stripes", sleeve = "#9DB86B", accent = "#EEF4E2", pattern = "stripes", price = 150, level = 3 },
	{ id = "sunny_hearts", name = "Sunny Hearts", sleeve = "#FFE08A", accent = "#F08DA8", pattern = "hearts", price = 180, level = 3 },
	{ id = "taro_stars", name = "Taro Stars", sleeve = "#B79BDD", accent = "#FFF3B0", pattern = "stars", price = 220, level = 4 },
	{ id = "ocean_stripes", name = "Ocean Stripes", sleeve = "#8EC5E8", accent = "#FFFFFF", pattern = "stripes", price = 260, level = 5 },
	{ id = "midnight_dots", name = "Midnight Dots", sleeve = "#3E4A6B", accent = "#F2C14E", pattern = "dots", price = 340, level = 6 },
	-- Journal gifts (Best Friends with that guest).
	{ id = "royal_gold", name = "Royal Gold", sleeve = "#E8C15A", accent = "#FFFFFF", pattern = "stars", from = "duchess_dot" },
	{ id = "grandma_floral", name = "Grandma's Garden", sleeve = "#F7E6CC", accent = "#E58FA6", pattern = "hearts", from = "grandma" },
	{ id = "scholar_plaid", name = "Scholar Plaid", sleeve = "#7E9C6A", accent = "#E8D7B5", pattern = "stripes", from = "professor_oolong" },
	{ id = "team_spirit", name = "Team Spirit", sleeve = "#F08A5D", accent = "#FFFFFF", pattern = "band", from = "coach_riley" },
}

local byId: { [string]: Design } = {}
for _, d in Designs do
	assert(byId[d.id] == nil, "duplicate cup design " .. d.id)
	byId[d.id] = d
end

return { Designs = Designs, ById = byId, Default = "plain" }
