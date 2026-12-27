--!strict
-- Café furniture catalog (0.6.0). Every item is built from a few plain parts (no meshes, no free
-- models, no scripts) by shared/FurnitureBuilder, so the server model and the client placement
-- preview are identical. Items carry a theme tag for the catalog filter, but any mix is allowed.
--
-- Footprint `w` x `d` is in grid cells (Cell studs each) before rotation. `layer = "rug"` items are
-- flat: they may sit under other furniture and on walk paths, but never on another rug.
-- Parts: { shape, sx, sy, sz, px, py, pz, color, material? }   (position = part centre, studs,
-- relative to the item's floor centre; shape "b" box, "c" upright cylinder (sx = diameter,
-- sy = height), "s" ball (sx = diameter). color is a hex string or "accent" (the shop's colour).
-- `light` adds a warm PointLight to the part with that index (brightened at night).

export type PartDef = { any }
export type Item = {
	id: string,
	name: string,
	category: string,
	theme: string,
	price: number,
	unlockLevel: number,
	w: number,
	d: number,
	layer: string?,
	parts: { PartDef },
	light: { part: number, range: number, brightness: number }?,
}

local Themes = {
	{ id = "strawberry_milk", name = "Strawberry Milk", color = "#F4B8C8" },
	{ id = "matcha_garden", name = "Matcha Garden", color = "#B8CBA3" },
	{ id = "taro_dream", name = "Taro Dream", color = "#C5B4E3" },
	{ id = "brown_sugar", name = "Brown Sugar", color = "#B0805F" },
	{ id = "sakura", name = "Sakura Blossom", color = "#F7C6D9" },
	{ id = "minimal", name = "Minimalist Tea House", color = "#D9D2C5" },
}

local Categories = {
	{ id = "tables", name = "Tables", icon = "🪑" },
	{ id = "seating", name = "Seats", icon = "🛋" },
	{ id = "plants", name = "Plants", icon = "🪴" },
	{ id = "lighting", name = "Lights", icon = "🏮" },
	{ id = "rugs", name = "Rugs", icon = "🟫" },
	{ id = "shelves", name = "Shelves", icon = "📚" },
	{ id = "signs", name = "Signs", icon = "🪧" },
	{ id = "decor", name = "Decor", icon = "✨" },
}

-- Shared colours
local OAK, WALNUT, CREAM, LEAF, POT = "#C89B74", "#7E563E", "#F4ECE2", "#7FA35B", "#D98C6A"
local PINK, ROSE, TARO, LILAC, SAGE, STONE = "#F4B8C8", "#D9839C", "#9C86C9", "#D8CCEB", "#B8CBA3", "#CFC8BC"

local function tableTop(top: string, leg: string, d: number?): { PartDef }
	local s = d or 3.2
	return { { "c", s, 0.3, s, 0, 2.6, 0, top, "Wood" }, { "c", 0.4, 2.4, 0.4, 0, 1.25, 0, leg, "Wood" }, { "c", 1.6, 0.2, 1.6, 0, 0.1, 0, leg, "Wood" } }
end

local list: { Item } = {
	-- Tables -----------------------------------------------------------------
	{ id = "table_round_oak", name = "Round Oak Table", category = "tables", theme = "brown_sugar", price = 60, unlockLevel = 1, w = 2, d = 2,
		parts = tableTop(OAK, WALNUT) },
	{ id = "table_square_white", name = "Tea House Table", category = "tables", theme = "minimal", price = 70, unlockLevel = 2, w = 2, d = 2,
		parts = { { "b", 3.4, 0.25, 3.4, 0, 2.5, 0, "#ECEAE5", "SmoothPlastic" }, { "b", 0.3, 2.4, 0.3, -1.4, 1.2, -1.4, "#BDB5A8" }, { "b", 0.3, 2.4, 0.3, 1.4, 1.2, -1.4, "#BDB5A8" },
			{ "b", 0.3, 2.4, 0.3, -1.4, 1.2, 1.4, "#BDB5A8" }, { "b", 0.3, 2.4, 0.3, 1.4, 1.2, 1.4, "#BDB5A8" } } },
	{ id = "table_strawberry", name = "Strawberry Table", category = "tables", theme = "strawberry_milk", price = 90, unlockLevel = 2, w = 2, d = 2,
		parts = { { "c", 3.2, 0.3, 3.2, 0, 2.6, 0, PINK, "SmoothPlastic" }, { "c", 0.5, 2.4, 0.5, 0, 1.25, 0, CREAM }, { "s", 0.5, 0.5, 0.5, 0, 2.95, 0, "#E0485F" },
			{ "c", 1.8, 0.2, 1.8, 0, 0.1, 0, ROSE } } },
	{ id = "table_low_taro", name = "Cloud Coffee Table", category = "tables", theme = "taro_dream", price = 80, unlockLevel = 3, w = 2, d = 2,
		parts = { { "c", 3.4, 0.5, 3.4, 0, 1.3, 0, LILAC, "SmoothPlastic" }, { "c", 2.2, 1.1, 2.2, 0, 0.55, 0, TARO } } },
	{ id = "picnic_table", name = "Garden Picnic Table", category = "tables", theme = "matcha_garden", price = 140, unlockLevel = 3, w = 3, d = 2,
		parts = { { "b", 5.6, 0.3, 2.4, 0, 2.6, 0, OAK, "WoodPlanks" }, { "b", 5.6, 0.25, 0.9, 0, 1.5, -1.6, OAK, "WoodPlanks" }, { "b", 5.6, 0.25, 0.9, 0, 1.5, 1.6, OAK, "WoodPlanks" },
			{ "b", 0.3, 2.5, 3.8, -2.4, 1.25, 0, WALNUT, "Wood" }, { "b", 0.3, 2.5, 3.8, 2.4, 1.25, 0, WALNUT, "Wood" } } },

	-- Seating ----------------------------------------------------------------
	{ id = "chair_oak", name = "Oak Café Chair", category = "seating", theme = "brown_sugar", price = 40, unlockLevel = 1, w = 1, d = 1,
		parts = { { "b", 1.5, 0.25, 1.5, 0, 1.6, 0, OAK, "Wood" }, { "b", 1.5, 1.8, 0.2, 0, 2.6, -0.65, OAK, "Wood" }, { "b", 0.2, 1.5, 0.2, -0.6, 0.75, -0.6, WALNUT },
			{ "b", 0.2, 1.5, 0.2, 0.6, 0.75, -0.6, WALNUT }, { "b", 0.2, 1.5, 0.2, -0.6, 0.75, 0.6, WALNUT }, { "b", 0.2, 1.5, 0.2, 0.6, 0.75, 0.6, WALNUT } } },
	{ id = "stool_taro", name = "Taro Stool", category = "seating", theme = "taro_dream", price = 45, unlockLevel = 1, w = 1, d = 1,
		parts = { { "c", 1.5, 0.45, 1.5, 0, 1.9, 0, TARO, "Fabric" }, { "c", 0.35, 1.7, 0.35, 0, 0.85, 0, "#E8E4EE", "Metal" }, { "c", 1.2, 0.15, 1.2, 0, 0.08, 0, "#E8E4EE", "Metal" } } },
	{ id = "chair_strawberry", name = "Strawberry Armchair", category = "seating", theme = "strawberry_milk", price = 75, unlockLevel = 2, w = 1, d = 1,
		parts = { { "b", 1.7, 0.7, 1.6, 0, 0.9, 0, PINK, "Fabric" }, { "b", 1.7, 1.5, 0.4, 0, 1.8, -0.6, ROSE, "Fabric" }, { "b", 0.35, 0.8, 1.4, -0.75, 1.5, 0.05, ROSE, "Fabric" },
			{ "b", 0.35, 0.8, 1.4, 0.75, 1.5, 0.05, ROSE, "Fabric" } } },
	{ id = "cushion_sakura", name = "Sakura Floor Cushion", category = "seating", theme = "sakura", price = 35, unlockLevel = 1, w = 1, d = 1,
		parts = { { "b", 1.7, 0.45, 1.7, 0, 0.23, 0, "#F7C6D9", "Fabric" }, { "s", 0.35, 0.35, 0.35, 0, 0.5, 0, "#E58FB0" } } },
	{ id = "bench_garden", name = "Garden Bench", category = "seating", theme = "matcha_garden", price = 80, unlockLevel = 2, w = 2, d = 1,
		parts = { { "b", 3.6, 0.3, 1.4, 0, 1.6, 0, OAK, "WoodPlanks" }, { "b", 3.6, 1.0, 0.2, 0, 2.4, -0.6, OAK, "WoodPlanks" }, { "b", 0.3, 1.5, 1.2, -1.5, 0.75, 0, "#5F7F4B", "Metal" },
			{ "b", 0.3, 1.5, 1.2, 1.5, 0.75, 0, "#5F7F4B", "Metal" } } },

	-- Plants -----------------------------------------------------------------
	{ id = "potted_fern", name = "Potted Fern", category = "plants", theme = "matcha_garden", price = 30, unlockLevel = 1, w = 1, d = 1,
		parts = { { "c", 1.3, 1.2, 1.3, 0, 0.6, 0, POT, "Slate" }, { "s", 1.9, 1.9, 1.9, 0, 1.9, 0, LEAF, "Grass" } } },
	{ id = "bonsai", name = "Little Bonsai", category = "plants", theme = "minimal", price = 70, unlockLevel = 3, w = 1, d = 1,
		parts = { { "b", 1.4, 0.5, 1.0, 0, 0.25, 0, "#8F8A84", "Slate" }, { "c", 0.25, 1.2, 0.25, 0, 1.1, 0, WALNUT, "Wood" }, { "s", 1.2, 1.2, 1.2, 0.3, 1.8, 0, "#6E8F57", "Grass" },
			{ "s", 0.8, 0.8, 0.8, -0.4, 1.5, 0.1, "#6E8F57", "Grass" } } },
	{ id = "sakura_sapling", name = "Sakura Sapling", category = "plants", theme = "sakura", price = 120, unlockLevel = 4, w = 1, d = 1,
		parts = { { "c", 1.4, 1.0, 1.4, 0, 0.5, 0, CREAM, "Plaster" }, { "c", 0.35, 2.6, 0.35, 0, 2.2, 0, "#6B3E35", "Wood" }, { "s", 2.4, 2.4, 2.4, 0, 3.9, 0, "#F7C6D9", "Grass" },
			{ "s", 1.3, 1.3, 1.3, 0.8, 3.4, 0.3, "#F4AFC8", "Grass" } } },
	{ id = "flower_planter", name = "Berry Flower Planter", category = "plants", theme = "strawberry_milk", price = 60, unlockLevel = 2, w = 2, d = 1,
		parts = { { "b", 3.4, 1.0, 1.2, 0, 0.5, 0, CREAM, "Plaster" }, { "s", 0.8, 0.8, 0.8, -1.1, 1.2, 0, "#F48FA8" }, { "s", 0.8, 0.8, 0.8, 0, 1.25, 0, "#FFFFFF" },
			{ "s", 0.8, 0.8, 0.8, 1.1, 1.2, 0, "#F48FA8" }, { "b", 3.2, 0.3, 1.0, 0, 1.0, 0, LEAF, "Grass" } } },
	{ id = "bamboo_pot", name = "Bamboo Pot", category = "plants", theme = "minimal", price = 55, unlockLevel = 2, w = 1, d = 1,
		parts = { { "b", 1.3, 0.9, 1.3, 0, 0.45, 0, "#4A4642", "Slate" }, { "c", 0.22, 4.0, 0.22, -0.25, 2.8, 0, "#9DB86B", "Wood" }, { "c", 0.22, 3.4, 0.22, 0.25, 2.5, 0.2, "#9DB86B", "Wood" },
			{ "c", 0.22, 3.0, 0.22, 0.1, 2.3, -0.3, "#9DB86B", "Wood" } } },

	-- Lighting (warm lamps, brighter at night) -------------------------------
	{ id = "paper_lantern", name = "Paper Lantern Stand", category = "lighting", theme = "sakura", price = 80, unlockLevel = 2, w = 1, d = 1,
		parts = { { "c", 0.25, 4.0, 0.25, 0, 2.0, 0, "#6B3E35", "Wood" }, { "s", 1.6, 1.6, 1.6, 0, 4.4, 0, "#FBE3D6", "SmoothPlastic" }, { "c", 1.0, 0.2, 1.0, 0, 0.1, 0, "#6B3E35", "Wood" } },
		light = { part = 2, range = 12, brightness = 0.6 } },
	{ id = "floor_lamp_taro", name = "Taro Floor Lamp", category = "lighting", theme = "taro_dream", price = 75, unlockLevel = 2, w = 1, d = 1,
		parts = { { "c", 0.2, 4.4, 0.2, 0, 2.2, 0, "#E8E4EE", "Metal" }, { "c", 1.6, 1.0, 1.6, 0, 4.8, 0, LILAC, "Fabric" }, { "c", 1.1, 0.2, 1.1, 0, 0.1, 0, "#E8E4EE", "Metal" } },
		light = { part = 2, range = 12, brightness = 0.6 } },
	{ id = "garden_lantern", name = "Stone Garden Lantern", category = "lighting", theme = "matcha_garden", price = 65, unlockLevel = 1, w = 1, d = 1,
		parts = { { "b", 1.0, 1.4, 1.0, 0, 0.7, 0, STONE, "Slate" }, { "b", 1.1, 0.9, 1.1, 0, 1.85, 0, "#FFE7B8", "SmoothPlastic" }, { "b", 1.5, 0.3, 1.5, 0, 2.45, 0, STONE, "Slate" } },
		light = { part = 2, range = 10, brightness = 0.5 } },
	{ id = "brown_sugar_lamp", name = "Caramel Table Lamp", category = "lighting", theme = "brown_sugar", price = 70, unlockLevel = 2, w = 1, d = 1,
		parts = { { "c", 1.2, 1.6, 1.2, 0, 0.8, 0, WALNUT, "Wood" }, { "c", 0.2, 1.0, 0.2, 0, 2.1, 0, "#E9C46A", "Metal" }, { "c", 1.5, 0.9, 1.5, 0, 2.9, 0, "#F3D9B1", "Fabric" } },
		light = { part = 3, range = 10, brightness = 0.55 } },

	-- Rugs (flat, can go under furniture) ------------------------------------
	{ id = "rug_strawberry", name = "Strawberry Round Rug", category = "rugs", theme = "strawberry_milk", price = 50, unlockLevel = 1, w = 2, d = 2, layer = "rug",
		parts = { { "c", 3.8, 0.08, 3.8, 0, 0.04, 0, PINK, "Fabric" }, { "c", 2.6, 0.1, 2.6, 0, 0.05, 0, CREAM, "Fabric" } } },
	{ id = "rug_matcha", name = "Matcha Stripe Rug", category = "rugs", theme = "matcha_garden", price = 60, unlockLevel = 2, w = 3, d = 2, layer = "rug",
		parts = { { "b", 5.8, 0.08, 3.8, 0, 0.04, 0, SAGE, "Fabric" }, { "b", 5.8, 0.1, 0.6, 0, 0.05, -0.9, "#7FA35B", "Fabric" }, { "b", 5.8, 0.1, 0.6, 0, 0.05, 0.9, "#7FA35B", "Fabric" } } },
	{ id = "rug_taro_cloud", name = "Taro Cloud Rug", category = "rugs", theme = "taro_dream", price = 80, unlockLevel = 3, w = 3, d = 3, layer = "rug",
		parts = { { "c", 5.0, 0.08, 5.0, 0, 0.04, 0, LILAC, "Fabric" }, { "c", 2.4, 0.09, 2.4, -1.6, 0.045, 1.4, LILAC, "Fabric" }, { "c", 2.4, 0.09, 2.4, 1.6, 0.045, -1.4, LILAC, "Fabric" } } },
	{ id = "tatami_mat", name = "Tatami Mat", category = "rugs", theme = "minimal", price = 70, unlockLevel = 2, w = 2, d = 3, layer = "rug",
		parts = { { "b", 3.8, 0.1, 5.8, 0, 0.05, 0, "#D9CB9E", "Fabric" }, { "b", 3.8, 0.12, 0.25, 0, 0.06, -2.8, "#5F7F4B", "Fabric" }, { "b", 3.8, 0.12, 0.25, 0, 0.06, 2.8, "#5F7F4B", "Fabric" } } },

	-- Shelves ----------------------------------------------------------------
	{ id = "shelf_jars", name = "Brown Sugar Jar Shelf", category = "shelves", theme = "brown_sugar", price = 110, unlockLevel = 3, w = 2, d = 1,
		parts = { { "b", 3.6, 4.4, 1.2, 0, 2.2, -0.2, WALNUT, "Wood" }, { "b", 3.2, 0.2, 1.0, 0, 1.6, 0, OAK, "Wood" }, { "b", 3.2, 0.2, 1.0, 0, 3.0, 0, OAK, "Wood" },
			{ "c", 0.6, 0.8, 0.6, -1.0, 2.1, 0.2, "#835F49", "Glass" }, { "c", 0.6, 0.8, 0.6, 0, 2.1, 0.2, "#E9C46A", "Glass" }, { "c", 0.6, 0.8, 0.6, 1.0, 3.5, 0.2, "#7A4A2A", "Glass" } } },
	{ id = "bookshelf_taro", name = "Cozy Bookshelf", category = "shelves", theme = "taro_dream", price = 120, unlockLevel = 3, w = 2, d = 1,
		parts = { { "b", 3.6, 4.6, 1.2, 0, 2.3, -0.2, "#E7DFF3", "Wood" }, { "b", 0.4, 1.1, 0.8, -1.2, 1.2, 0.1, TARO }, { "b", 0.4, 1.0, 0.8, -0.75, 1.15, 0.1, PINK },
			{ "b", 0.4, 1.2, 0.8, -0.3, 1.25, 0.1, SAGE }, { "b", 1.4, 0.4, 0.8, 0.6, 2.9, 0.1, "#F2C14E" }, { "s", 0.8, 0.8, 0.8, 0.9, 3.4, 0.1, "#FFFFFF" } } },
	{ id = "tea_tin_shelf", name = "Tea Tin Rack", category = "shelves", theme = "minimal", price = 100, unlockLevel = 2, w = 2, d = 1,
		parts = { { "b", 3.6, 0.25, 1.0, 0, 1.4, 0, "#E4DCCF", "Wood" }, { "b", 3.6, 0.25, 1.0, 0, 2.8, 0, "#E4DCCF", "Wood" }, { "b", 0.25, 3.2, 1.0, -1.7, 1.6, 0, "#BDB5A8" },
			{ "b", 0.25, 3.2, 1.0, 1.7, 1.6, 0, "#BDB5A8" }, { "c", 0.6, 0.8, 0.6, -0.8, 1.95, 0, "#9A5B34", "Metal" }, { "c", 0.6, 0.8, 0.6, 0.2, 1.95, 0, "#7FA35B", "Metal" },
			{ "c", 0.6, 0.8, 0.6, 0.8, 3.35, 0, "#C9D98A", "Metal" } } },

	-- Signs ------------------------------------------------------------------
	{ id = "sign_chalk", name = "Chalkboard A-Frame", category = "signs", theme = "brown_sugar", price = 45, unlockLevel = 1, w = 1, d = 1,
		parts = { { "b", 1.6, 2.6, 0.2, 0, 1.3, 0.35, "#46403C", "Slate" }, { "b", 1.6, 2.6, 0.2, 0, 1.3, -0.35, "#46403C", "Slate" }, { "b", 1.8, 0.2, 0.9, 0, 2.65, 0, OAK, "Wood" } } },
	{ id = "sign_strawberry", name = "Strawberry Sign", category = "signs", theme = "strawberry_milk", price = 55, unlockLevel = 2, w = 1, d = 1,
		parts = { { "c", 0.25, 2.4, 0.25, 0, 1.2, 0, CREAM, "Wood" }, { "s", 1.9, 1.9, 1.9, 0, 3.3, 0, "#E0485F" }, { "b", 1.2, 0.4, 0.6, 0, 4.3, 0, LEAF } } },
	{ id = "sakura_banner", name = "Sakura Noren Banner", category = "signs", theme = "sakura", price = 65, unlockLevel = 3, w = 2, d = 1,
		parts = { { "c", 0.25, 5.0, 0.25, -1.6, 2.5, 0, "#6B3E35", "Wood" }, { "c", 0.25, 5.0, 0.25, 1.6, 2.5, 0, "#6B3E35", "Wood" }, { "b", 3.4, 0.2, 0.2, 0, 4.9, 0, "#6B3E35", "Wood" },
			{ "b", 3.0, 2.0, 0.1, 0, 3.8, 0, "#F7C6D9", "Fabric" }, { "s", 0.7, 0.7, 0.2, 0, 3.8, 0.08, "#FFFFFF" } } },

	-- Decor ------------------------------------------------------------------
	{ id = "fruit_crate", name = "Fruit Crate", category = "decor", theme = "strawberry_milk", price = 45, unlockLevel = 1, w = 1, d = 1,
		parts = { { "b", 1.7, 1.0, 1.4, 0, 0.5, 0, OAK, "WoodPlanks" }, { "s", 0.5, 0.5, 0.5, -0.45, 1.15, -0.2, "#E0485F" }, { "s", 0.5, 0.5, 0.5, 0.1, 1.15, 0.25, "#FFB38A" },
			{ "s", 0.5, 0.5, 0.5, 0.5, 1.15, -0.25, "#E0485F" } } },
	{ id = "sugar_sacks", name = "Brown Sugar Sacks", category = "decor", theme = "brown_sugar", price = 30, unlockLevel = 1, w = 1, d = 1,
		parts = { { "b", 1.2, 1.4, 1.0, -0.2, 0.7, 0, "#D9B98C", "Fabric" }, { "b", 1.0, 1.0, 0.9, 0.4, 0.5, 0.3, "#C9A273", "Fabric" } } },
	{ id = "cat_bed", name = "Napping Café Cat", category = "decor", theme = "brown_sugar", price = 90, unlockLevel = 2, w = 1, d = 1,
		parts = { { "c", 1.8, 0.5, 1.8, 0, 0.25, 0, ROSE, "Fabric" }, { "s", 1.1, 0.7, 1.1, 0, 0.75, 0, "#E9A86A" }, { "s", 0.6, 0.6, 0.6, 0.45, 0.85, 0.3, "#E9A86A" } } },
	{ id = "zen_fountain", name = "Bamboo Water Basin", category = "decor", theme = "sakura", price = 220, unlockLevel = 4, w = 2, d = 2,
		parts = { { "c", 3.4, 1.0, 3.4, 0, 0.5, 0, STONE, "Slate" }, { "c", 2.8, 0.2, 2.8, 0, 1.0, 0, "#96CDE6", "Glass" }, { "c", 0.3, 2.2, 0.3, 1.2, 1.6, 0, "#9DB86B", "Wood" },
			{ "s", 0.6, 0.6, 0.6, -0.6, 1.1, 0.5, "#F7C6D9" } } },
	{ id = "giant_boba", name = "Giant Boba Cup Statue", category = "decor", theme = "taro_dream", price = 300, unlockLevel = 5, w = 2, d = 2,
		parts = { { "c", 2.6, 4.0, 2.6, 0, 2.2, 0, "#F3E6F7", "SmoothPlastic" }, { "c", 2.4, 2.4, 2.4, 0, 1.6, 0, TARO, "SmoothPlastic" }, { "c", 2.8, 0.3, 2.8, 0, 4.35, 0, "accent" },
			{ "c", 0.35, 2.4, 0.35, 0.4, 5.5, 0, "#FFFFFF" }, { "s", 0.5, 0.5, 0.5, -0.6, 0.9, 0.9, "#3B2A24" }, { "s", 0.5, 0.5, 0.5, 0.5, 0.8, 1.0, "#3B2A24" },
			{ "c", 2.4, 0.3, 2.4, 0, 0.15, 0, CREAM } } },
}

-- Floors, walls, outside paint and apron colours: chosen on their own, on top of whatever shop theme is active.
local Finishes = {
	floor = {
		{ id = "theme", name = "Match theme" },
		{ id = "oak", name = "Honey Oak", color = "#D6AE8A", material = "WoodPlanks" },
		{ id = "walnut", name = "Dark Walnut", color = "#8E5A4A", material = "WoodPlanks" },
		{ id = "pink_tile", name = "Strawberry Tile", color = "#F2C9D3", material = "Marble" },
		{ id = "sage_tile", name = "Matcha Tile", color = "#C7D3B4", material = "Marble" },
		{ id = "lavender", name = "Lavender Boards", color = "#D8CCEB", material = "WoodPlanks" },
		{ id = "stone", name = "Tea House Stone", color = "#D9D3C8", material = "Slate" },
	},
	wall = {
		{ id = "theme", name = "Match theme" },
		{ id = "cream", name = "Cream Plaster", color = "#F3E3CC", material = "Plaster" },
		{ id = "blush", name = "Blush Pink", color = "#F6DCE4", material = "Plaster" },
		{ id = "sage", name = "Soft Sage", color = "#E3EBD8", material = "Plaster" },
		{ id = "lilac", name = "Lilac Mist", color = "#E7DFF3", material = "Plaster" },
		{ id = "caramel", name = "Caramel Wood", color = "#C89B74", material = "Wood" },
		{ id = "paper", name = "Shoji Paper", color = "#F1ECE2", material = "Fabric" },
	},
	-- 0.7.1: outside paint, seen by every visitor. "accent" = awning stripes, umbrellas, sign posts, trim.
	accent = {
		{ id = "theme", name = "Match theme" },
		{ id = "berry", name = "Berry Pink", color = "#F08DA8" },
		{ id = "matcha", name = "Matcha Green", color = "#8DB36A" },
		{ id = "taro", name = "Taro Purple", color = "#A88BD8" },
		{ id = "sky", name = "Sky Blue", color = "#8EC5E8" },
		{ id = "sunny", name = "Sunny Mango", color = "#F2C14E" },
		{ id = "caramel", name = "Caramel", color = "#C98A4B" },
	},
	roof = {
		{ id = "theme", name = "Match theme" },
		{ id = "cocoa", name = "Cocoa Wood", color = "#6B4A3A", material = "Wood" },
		{ id = "rose", name = "Rose Tiles", color = "#C97B8E", material = "Slate" },
		{ id = "sage", name = "Sage Tiles", color = "#7E9C6A", material = "Slate" },
		{ id = "slate", name = "Blue Slate", color = "#6E7F95", material = "Slate" },
		{ id = "lilac", name = "Lilac Tiles", color = "#9C86C9", material = "Slate" },
		{ id = "cream", name = "Cream Thatch", color = "#E8D7B5", material = "Fabric" },
	},
	apron = {
		{ id = "none", name = "No apron" },
		{ id = "strawberry", name = "Strawberry", color = "#F4B8C8" },
		{ id = "matcha", name = "Matcha", color = "#9DB86B" },
		{ id = "taro", name = "Taro", color = "#B79BDD" },
		{ id = "brown_sugar", name = "Brown Sugar", color = "#835F49" },
		{ id = "sakura", name = "Sakura", color = "#F7C6D9" },
		{ id = "minimal", name = "Linen", color = "#E4DCCF" },
	},
}

local byId: { [string]: Item } = {}
for _, it in list do
	assert(byId[it.id] == nil, "duplicate furniture id " .. it.id)
	byId[it.id] = it
end
local finishById: { [string]: { [string]: any } } = {}
for kind, opts in Finishes do
	finishById[kind] = {}
	for _, o in opts do
		finishById[kind][o.id] = o
	end
end

return {
	List = list,
	ById = byId,
	Themes = Themes,
	Categories = Categories,
	Finishes = Finishes,
	FinishById = finishById,
	Cell = 2, -- studs per grid cell
	MaxPlaced = 40, -- per café
	MaxOwnedEach = 6, -- copies of one item you can buy
	FinishPrice = 0, -- floors, walls and aprons are free to change (cosmetic only)
	-- Café name rules (filtered by Roblox TextService before anyone sees it).
	Name = { min = 3, max = 20, cooldown = 30 },
}
