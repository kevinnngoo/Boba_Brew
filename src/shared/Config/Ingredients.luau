--!strict
-- Ingredient registry. Data only: no Roblox APIs, so it can be unit-tested.
-- color = hex used for liquid layers / topping beads. icon = short glyph shown next to the name
-- (names are always shown too, so we never rely on color alone).

export type Category = "cup" | "tea" | "addin" | "topping"
export type Ingredient = {
	id: string,
	name: string,
	category: Category,
	color: string,
	icon: string,
	unlockLevel: number,
	chunks: boolean?, -- fruit: little pieces float in the drink
	style: string?, -- visual hint for renderers: "milk", "layer", "streak", "bead", "cube", "foam", "jelly"
}

local list: { Ingredient } = {
	-- Cups
	{ id = "cup_regular", name = "Regular Cup", category = "cup", color = "#FFFFFF", icon = "🥤", unlockLevel = 1 },
	{ id = "cup_large", name = "Large Cup", category = "cup", color = "#FFFFFF", icon = "🥤", unlockLevel = 1 },

	-- Tea bases
	{ id = "black_tea", name = "Black Tea", category = "tea", color = "#9A5B34", icon = "🍂", unlockLevel = 1 },
	{ id = "jasmine_tea", name = "Jasmine Tea", category = "tea", color = "#EBD9A0", icon = "🌼", unlockLevel = 2 },
	{ id = "matcha", name = "Matcha", category = "tea", color = "#7FA35B", icon = "🍵", unlockLevel = 3 },
	{ id = "green_tea", name = "Green Tea", category = "tea", color = "#C9D98A", icon = "🍃", unlockLevel = 3 },
	{ id = "thai_tea", name = "Thai Tea", category = "tea", color = "#E8893A", icon = "🧡", unlockLevel = 3 },
	{ id = "oolong_tea", name = "Oolong Tea", category = "tea", color = "#B8863B", icon = "🫖", unlockLevel = 5 },

	-- Milks (style "milk": drawn as the creamy top layer)
	{ id = "milk", name = "Whole Milk", category = "addin", color = "#FBF6EC", icon = "🥛", unlockLevel = 1, style = "milk" },
	{ id = "coconut_milk", name = "Coconut Milk", category = "addin", color = "#FFFDF7", icon = "🥥", unlockLevel = 5, style = "milk" },
	{ id = "oat_milk", name = "Oat Milk", category = "addin", color = "#EFE2C8", icon = "🌾", unlockLevel = 7, style = "milk" },

	-- Fruit, syrups and flavors
	{ id = "brown_sugar", name = "Brown Sugar Syrup", category = "addin", color = "#7A4A2A", icon = "🍯", unlockLevel = 1, style = "streak" },
	{ id = "strawberry", name = "Strawberry", category = "addin", color = "#F48FA8", icon = "🍓", unlockLevel = 1, style = "layer", chunks = true },
	{ id = "taro", name = "Taro", category = "addin", color = "#B79BDD", icon = "🟣", unlockLevel = 2, style = "layer" },
	{ id = "mango", name = "Mango", category = "addin", color = "#FFC857", icon = "🥭", unlockLevel = 3, style = "layer", chunks = true },
	{ id = "peach", name = "Peach", category = "addin", color = "#FFB38A", icon = "🍑", unlockLevel = 4, style = "layer", chunks = true },
	{ id = "honeydew", name = "Honeydew", category = "addin", color = "#BFE3A8", icon = "🍈", unlockLevel = 4, style = "layer", chunks = true },
	{ id = "lychee", name = "Lychee", category = "addin", color = "#F7E1E6", icon = "⚪", unlockLevel = 5, style = "layer", chunks = true },
	{ id = "chocolate", name = "Chocolate", category = "addin", color = "#6B4226", icon = "🍫", unlockLevel = 5, style = "streak" },
	{ id = "blueberry", name = "Blueberry", category = "addin", color = "#7D8FD6", icon = "🫐", unlockLevel = 6, style = "layer", chunks = true },
	{ id = "vanilla", name = "Vanilla", category = "addin", color = "#F6EBC8", icon = "🌿", unlockLevel = 7, style = "streak" },
	{ id = "ube", name = "Ube", category = "addin", color = "#8E6CC4", icon = "🍠", unlockLevel = 7, style = "layer" },
	{ id = "honey", name = "Honey", category = "addin", color = "#E9B44C", icon = "🐝", unlockLevel = 8, style = "streak" },
	{ id = "caramel", name = "Caramel", category = "addin", color = "#C47F3A", icon = "🍬", unlockLevel = 9, style = "streak" },
	{ id = "sakura", name = "Sakura Syrup", category = "addin", color = "#F7C6D4", icon = "🌸", unlockLevel = 9, style = "layer" },

	-- Toppings
	{ id = "tapioca", name = "Tapioca Pearls", category = "topping", color = "#3B2418", icon = "⚫", unlockLevel = 1, style = "bead" },
	{ id = "cream_foam", name = "Cloud Foam", category = "topping", color = "#FFF8F0", icon = "☁️", unlockLevel = 2, style = "foam" },
	{ id = "mango_pearls", name = "Popping Mango Boba", category = "topping", color = "#FFB627", icon = "🟠", unlockLevel = 3, style = "bead" },
	{ id = "strawberry_pearls", name = "Popping Strawberry Boba", category = "topping", color = "#FF6F91", icon = "🔴", unlockLevel = 3, style = "bead" },
	{ id = "coconut_jelly", name = "Coconut Jelly", category = "topping", color = "#FFFFFF", icon = "🍡", unlockLevel = 4, style = "jelly" },
	{ id = "lychee_jelly", name = "Lychee Jelly", category = "topping", color = "#F4F1DE", icon = "⬜", unlockLevel = 5, style = "jelly" },
	{ id = "pudding", name = "Egg Pudding", category = "topping", color = "#F2C14E", icon = "🍮", unlockLevel = 6, style = "jelly" },
	{ id = "grass_jelly", name = "Grass Jelly", category = "topping", color = "#2F3B2A", icon = "⬛", unlockLevel = 6, style = "jelly" },
	{ id = "crystal_boba", name = "Crystal Boba", category = "topping", color = "#EAF4F4", icon = "💎", unlockLevel = 7, style = "bead" },
	{ id = "cheese_foam", name = "Cheese Foam", category = "topping", color = "#FFF3D6", icon = "🧀", unlockLevel = 7, style = "foam" },
	{ id = "golden_pearls", name = "Golden Pearls", category = "topping", color = "#D9A441", icon = "🟡", unlockLevel = 8, style = "bead" },
	{ id = "red_bean", name = "Red Bean", category = "topping", color = "#8B3A3A", icon = "🫘", unlockLevel = 9, style = "bead" },
	{ id = "rainbow_jelly", name = "Rainbow Jelly", category = "topping", color = "#C5B4E3", icon = "🌈", unlockLevel = 10, style = "jelly" },
}

local byId: { [string]: Ingredient } = {}
for _, ing in list do
	assert(byId[ing.id] == nil, "duplicate ingredient id " .. ing.id)
	byId[ing.id] = ing
end

local Ingredients = {
	List = list,
	ById = byId,
	-- Ice and sweetness are ordered levels; index distance matters for scoring.
	IceLevels = { "none", "less", "regular", "extra" },
	IceNames = { none = "No Ice", less = "Less Ice", regular = "Regular Ice", extra = "Extra Ice" },
	SweetLevels = { "none", "half", "regular", "extra" },
	SweetNames = { none = "Unsweetened", half = "Half Sweet", regular = "Regular Sweet", extra = "Extra Sweet" },
	MaxAddins = 3,
	MaxToppings = 3,
}

function Ingredients.get(id: string): Ingredient?
	return byId[id]
end

function Ingredients.isCategory(id: string, category: Category): boolean
	local ing = byId[id]
	return ing ~= nil and ing.category == category
end

function Ingredients.levelIndex(levels: { string }, value: string): number?
	for i, v in levels do
		if v == value then
			return i
		end
	end
	return nil
end

return Ingredients
