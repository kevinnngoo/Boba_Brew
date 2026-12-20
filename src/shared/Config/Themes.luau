--!strict
-- Shop theme presets (spec §14: start with presets, not a free-build editor).
-- Each role recolors the matching parts of your shop (attribute "ThemeRole").
-- accent = nil means "use this shop's own plot accent color".
export type Theme = {
	id: string,
	name: string,
	cost: number,
	unlockLevel: number,
	description: string,
	colors: { wall: string, floor: string, trim: string, roof: string, awning: string, accent: string? },
}

-- Wall/awning tones were toned down after the first playtest: near-white plaster glared.
local list: { Theme } = {
	{ id = "classic", name = "Classic Cream", cost = 0, unlockLevel = 1, description = "Warm cream walls and honey wood.",
		colors = { wall = "#F3E3CC", floor = "#D6AE8A", trim = "#B07D5B", roof = "#7E563E", awning = "#F4ECE2" } },
	{ id = "strawberry_cafe", name = "Strawberry Café", cost = 250, unlockLevel = 2, description = "Pink, sweet and berry-bright.",
		colors = { wall = "#F6DCE4", floor = "#E9B9C6", trim = "#D9839C", roof = "#B9667F", awning = "#F4ECE2", accent = "#F4B8C8" } },
	{ id = "matcha_garden", name = "Matcha Garden", cost = 300, unlockLevel = 3, description = "Fresh greens and garden wood.",
		colors = { wall = "#E3EBD8", floor = "#C9B79C", trim = "#7FA35B", roof = "#5F7F4B", awning = "#F7E6CC", accent = "#B8CBA3" } },
	{ id = "taro_dream", name = "Taro Dream", cost = 350, unlockLevel = 4, description = "Lavender clouds and soft purple trim.",
		colors = { wall = "#E7DFF3", floor = "#D8CCEB", trim = "#9C86C9", roof = "#7E6AAE", awning = "#F4ECE2", accent = "#C5B4E3" } },
	{ id = "ocean_breeze", name = "Ocean Breeze", cost = 400, unlockLevel = 4, description = "Seaside blues and driftwood.",
		colors = { wall = "#DCECF3", floor = "#D9C7A8", trim = "#6FA8C7", roof = "#4F7F9E", awning = "#F4ECE2", accent = "#BFE3F2" } },
	{ id = "cherry_blossom", name = "Cherry Blossom Café", cost = 450, unlockLevel = 5, description = "Blossom pink with dark cherry wood.",
		colors = { wall = "#F7E2E8", floor = "#8E5A4A", trim = "#6B3E35", roof = "#4E2C27", awning = "#F7C6D9", accent = "#F7C6D9" } },
	{ id = "modern_minimal", name = "Modern Minimalist", cost = 450, unlockLevel = 5, description = "Clean white, stone grey and light oak.",
		colors = { wall = "#ECEAE5", floor = "#E4DCCF", trim = "#BDB5A8", roof = "#8F8A84", awning = "#ECEAE5", accent = "#D9D2C5" } },
	{ id = "cottage_tea", name = "Cottagecore Tea Shop", cost = 550, unlockLevel = 6, description = "Butter yellow, sage and rustic beams.",
		colors = { wall = "#F5E8C3", floor = "#B88E66", trim = "#8C6A48", roof = "#6E7F5A", awning = "#F4ECE2", accent = "#F2C14E" } },
}

local byId: { [string]: Theme } = {}
for _, t in list do
	byId[t.id] = t
end

return { List = list, ById = byId, Default = "classic" }
