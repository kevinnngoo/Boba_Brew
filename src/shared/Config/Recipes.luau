--!strict
-- Data-driven recipe list. Add a drink by appending an entry here: no gameplay code changes needed.
-- tea = nil means the drink has no tea base (e.g. Brown Sugar Boba).
-- hidden recipes are not ordered by customers until discovered by experimenting; `hint` guides players.

export type Recipe = {
	id: string,
	name: string,
	tea: string?,
	addins: { string },
	toppings: { string },
	unlockLevel: number,
	unlockCost: number, -- coins to learn once the level is reached (0 = free)
	baseReward: number,
	hidden: boolean?,
	discoveryReward: number?,
	description: string,
	hint: string,
	lid: string, -- lid/straw accent color
}

local list: { Recipe } = {
	{ id = "classic_milk_tea", name = "Classic Milk Tea", tea = "black_tea", addins = { "milk" }, toppings = { "tapioca" },
		unlockLevel = 1, unlockCost = 0, baseReward = 14, lid = "#F7E6CC",
		description = "The cozy classic. Smooth black tea, creamy milk, chewy pearls.", hint = "Black tea + milk + tapioca." },
	{ id = "brown_sugar_boba", name = "Brown Sugar Boba", addins = { "milk", "brown_sugar" }, toppings = { "tapioca" },
		unlockLevel = 1, unlockCost = 0, baseReward = 16, lid = "#89634D",
		description = "Tiger-striped milk with warm brown sugar. No tea needed!", hint = "Milk + brown sugar + tapioca. Skip the tea." },
	{ id = "strawberry_milk_tea", name = "Strawberry Milk Tea", tea = "black_tea", addins = { "milk", "strawberry" }, toppings = {},
		unlockLevel = 1, unlockCost = 0, baseReward = 15, lid = "#F4B8C8",
		description = "Pink, sweet and sunny.", hint = "Black tea + milk + strawberry." },
	{ id = "matcha_latte", name = "Matcha Latte", tea = "matcha", addins = { "milk" }, toppings = {},
		unlockLevel = 2, unlockCost = 100, baseReward = 19, lid = "#B8CBA3",
		description = "Earthy green matcha floating on milk.", hint = "Matcha + milk." },
	{ id = "taro_milk_tea", name = "Taro Milk Tea", addins = { "milk", "taro" }, toppings = { "tapioca" },
		unlockLevel = 2, unlockCost = 130, baseReward = 21, lid = "#C5B4E3",
		description = "Dreamy lavender and nutty-sweet.", hint = "Milk + taro + tapioca." },
	{ id = "mango_fruit_tea", name = "Mango Fruit Tea", tea = "green_tea", addins = { "mango" }, toppings = { "mango_pearls" },
		unlockLevel = 3, unlockCost = 200, baseReward = 23, lid = "#FFC857",
		description = "A tropical sunset in a cup.", hint = "Green tea + mango + mango popping pearls." },
	{ id = "peach_jasmine_tea", name = "Peach Jasmine Tea", tea = "jasmine_tea", addins = { "peach" }, toppings = {},
		unlockLevel = 3, unlockCost = 200, baseReward = 22, lid = "#FFB38A",
		description = "Floral jasmine with juicy peach.", hint = "Jasmine tea + peach." },
	{ id = "thai_milk_tea", name = "Thai Milk Tea", tea = "thai_tea", addins = { "milk" }, toppings = {},
		unlockLevel = 4, unlockCost = 280, baseReward = 24, lid = "#E8893A",
		description = "Bright orange, spiced and creamy.", hint = "Thai tea + milk." },
	{ id = "chocolate_boba", name = "Chocolate Boba", addins = { "milk", "chocolate" }, toppings = { "tapioca" },
		unlockLevel = 4, unlockCost = 280, baseReward = 24, lid = "#6B4226",
		description = "Cocoa milk with pearls. Dessert in a cup.", hint = "Milk + chocolate + tapioca." },
	{ id = "lychee_green_tea", name = "Lychee Green Tea", tea = "green_tea", addins = { "lychee" }, toppings = { "lychee_jelly" },
		unlockLevel = 5, unlockCost = 380, baseReward = 27, lid = "#F7E1E6",
		description = "Light, floral and refreshing.", hint = "Green tea + lychee + lychee jelly." },
	{ id = "blueberry_cloud_tea", name = "Blueberry Cloud Tea", tea = "oolong_tea", addins = { "milk", "blueberry" }, toppings = { "cream_foam" },
		unlockLevel = 6, unlockCost = 460, baseReward = 30, lid = "#7D8FD6",
		description = "Oolong and blueberry under a fluffy cloud.", hint = "Oolong + milk + blueberry + cloud foam." },
	{ id = "rainbow_pearl_tea", name = "Rainbow Pearl Tea", tea = "jasmine_tea", addins = { "strawberry", "mango" },
		toppings = { "strawberry_pearls", "mango_pearls", "rainbow_jelly" },
		unlockLevel = 7, unlockCost = 600, baseReward = 36, lid = "#C5B4E3",
		description = "Every color of the village in one cup.", hint = "Jasmine + strawberry + mango + three colorful toppings." },

	-- Secret recipes: discovered by experimenting at your own shop (no purchase, no randomness).
	{ id = "strawberry_cloud", name = "Strawberry Cloud", addins = { "milk", "strawberry" }, toppings = { "cream_foam" },
		unlockLevel = 2, unlockCost = 0, baseReward = 24, hidden = true, discoveryReward = 60, lid = "#F4B8C8",
		description = "Strawberry milk wearing a fluffy hat.", hint = "Strawberry milk with no tea... and something cloudy on top." },
	{ id = "golden_mango", name = "Golden Mango", tea = "oolong_tea", addins = { "milk", "mango" }, toppings = { "pudding" },
		unlockLevel = 5, unlockCost = 0, baseReward = 32, hidden = true, discoveryReward = 90, lid = "#F2C14E",
		description = "Toasty oolong, mango cream and golden pudding.", hint = "A golden pudding loves mango and a roasty tea." },
	{ id = "midnight_taro", name = "Midnight Taro", tea = "black_tea", addins = { "taro", "chocolate" }, toppings = { "grass_jelly" },
		unlockLevel = 6, unlockCost = 0, baseReward = 34, hidden = true, discoveryReward = 100, lid = "#4B3F72",
		description = "Taro and cocoa under a starless sky.", hint = "Purple + chocolate + the darkest jelly, on black tea." },
}

local byId: { [string]: Recipe } = {}
for _, r in list do
	assert(byId[r.id] == nil, "duplicate recipe id " .. r.id)
	byId[r.id] = r
end

return {
	List = list,
	ById = byId,
	StarterIds = { "classic_milk_tea", "brown_sugar_boba", "strawberry_milk_tea" },
	TutorialRecipeId = "classic_milk_tea",
}
