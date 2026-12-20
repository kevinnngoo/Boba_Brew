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
	tier: string, -- "starter" | "intermediate" | "advanced" | "signature" (recipe book sections + collections)
}

local list: { Recipe } = {
	-- Starter: the first six, all learnable in the first session.
	{ id = "classic_milk_tea", name = "Classic Milk Tea", tier = "starter", tea = "black_tea", addins = { "milk" }, toppings = { "tapioca" },
		unlockLevel = 1, unlockCost = 0, baseReward = 14, lid = "#F7E6CC",
		description = "The cozy classic. Smooth black tea, creamy milk, chewy pearls.", hint = "Black tea + milk + tapioca." },
	{ id = "brown_sugar_boba", name = "Brown Sugar Boba", tier = "starter", addins = { "milk", "brown_sugar" }, toppings = { "tapioca" },
		unlockLevel = 1, unlockCost = 0, baseReward = 16, lid = "#89634D",
		description = "Tiger-striped milk with warm brown sugar. No tea needed!", hint = "Milk + brown sugar + tapioca. Skip the tea." },
	{ id = "strawberry_milk_tea", name = "Strawberry Milk Tea", tier = "starter", tea = "black_tea", addins = { "milk", "strawberry" }, toppings = {},
		unlockLevel = 1, unlockCost = 0, baseReward = 15, lid = "#F4B8C8",
		description = "Pink, sweet and sunny.", hint = "Black tea + milk + strawberry." },
	{ id = "jasmine_milk_tea", name = "Jasmine Milk Tea", tier = "starter", tea = "jasmine_tea", addins = { "milk" }, toppings = { "tapioca" },
		unlockLevel = 2, unlockCost = 45, baseReward = 17, lid = "#F3E6B5",
		description = "Flowery jasmine softened with milk.", hint = "Jasmine tea + milk + tapioca." },
	{ id = "taro_milk_tea", name = "Taro Milk Tea", tier = "starter", addins = { "milk", "taro" }, toppings = { "tapioca" },
		unlockLevel = 2, unlockCost = 130, baseReward = 19, lid = "#C5B4E3",
		description = "Dreamy lavender and nutty-sweet.", hint = "Milk + taro + tapioca." },
	{ id = "thai_milk_tea", name = "Thai Milk Tea", tier = "starter", tea = "thai_tea", addins = { "milk" }, toppings = {},
		unlockLevel = 3, unlockCost = 180, baseReward = 20, lid = "#E8893A",
		description = "Bright orange, spiced and creamy.", hint = "Thai tea + milk." },

	-- Intermediate: new teas, fruit and jellies.
	{ id = "matcha_latte", name = "Matcha Latte Boba", tier = "intermediate", tea = "matcha", addins = { "milk" }, toppings = { "tapioca" },
		unlockLevel = 3, unlockCost = 200, baseReward = 21, lid = "#B8CBA3",
		description = "Earthy green matcha floating on milk, with pearls.", hint = "Matcha + milk + tapioca." },
	{ id = "mango_fruit_tea", name = "Mango Green Tea", tier = "intermediate", tea = "green_tea", addins = { "mango" }, toppings = { "mango_pearls" },
		unlockLevel = 3, unlockCost = 220, baseReward = 23, lid = "#FFC857",
		description = "A tropical sunset in a cup.", hint = "Green tea + mango + popping mango boba." },
	{ id = "honeydew_milk_tea", name = "Honeydew Milk Tea", tier = "intermediate", tea = "green_tea", addins = { "milk", "honeydew" }, toppings = { "tapioca" },
		unlockLevel = 4, unlockCost = 260, baseReward = 24, lid = "#BFE3A8",
		description = "Pale green, melon-sweet and creamy.", hint = "Green tea + milk + honeydew + tapioca." },
	{ id = "peach_jasmine_tea", name = "Peach Fruit Tea", tier = "intermediate", tea = "green_tea", addins = { "peach" }, toppings = { "coconut_jelly" },
		unlockLevel = 4, unlockCost = 260, baseReward = 24, lid = "#FFB38A",
		description = "Juicy peach over light green tea.", hint = "Green tea + peach + coconut jelly." },
	{ id = "lychee_green_tea", name = "Lychee Jasmine Tea", tier = "intermediate", tea = "jasmine_tea", addins = { "lychee" }, toppings = { "lychee_jelly" },
		unlockLevel = 5, unlockCost = 320, baseReward = 26, lid = "#F7E1E6",
		description = "Light, floral and refreshing.", hint = "Jasmine tea + lychee + lychee jelly." },
	{ id = "chocolate_boba", name = "Chocolate Milk Tea", tier = "intermediate", tea = "black_tea", addins = { "milk", "chocolate" }, toppings = { "tapioca" },
		unlockLevel = 5, unlockCost = 320, baseReward = 26, lid = "#6B4226",
		description = "Cocoa milk tea with pearls. Dessert in a cup.", hint = "Black tea + milk + chocolate + tapioca." },
	{ id = "coconut_milk_tea", name = "Coconut Milk Tea", tier = "intermediate", tea = "black_tea", addins = { "coconut_milk" }, toppings = { "coconut_jelly" },
		unlockLevel = 5, unlockCost = 340, baseReward = 26, lid = "#FFF6E5",
		description = "Island-smooth coconut over black tea.", hint = "Black tea + coconut milk + coconut jelly." },
	{ id = "strawberry_matcha", name = "Strawberry Matcha", tier = "intermediate", tea = "matcha", addins = { "milk", "strawberry" }, toppings = {},
		unlockLevel = 6, unlockCost = 380, baseReward = 28, lid = "#E9A7B8",
		description = "Pink on the bottom, green on top.", hint = "Matcha + milk + strawberry." },

	-- Advanced: more steps, foams and fancy toppings.
	{ id = "creme_brulee_boba", name = "Crème Brûlée Boba", tier = "advanced", tea = "black_tea", addins = { "milk", "brown_sugar" }, toppings = { "pudding", "cheese_foam" },
		unlockLevel = 7, unlockCost = 460, baseReward = 31, lid = "#D9A05B",
		description = "Caramelised custard vibes under a salty-sweet foam.", hint = "Black tea + milk + brown sugar + egg pudding + cheese foam." },
	{ id = "ube_coconut_latte", name = "Ube Coconut Latte", tier = "advanced", addins = { "coconut_milk", "ube" }, toppings = { "crystal_boba" },
		unlockLevel = 7, unlockCost = 480, baseReward = 31, lid = "#8E6CC4",
		description = "Deep purple ube swirled into coconut milk.", hint = "Coconut milk + ube + crystal boba. No tea." },
	{ id = "mango_cloud_tea", name = "Mango Cloud Tea", tier = "advanced", tea = "green_tea", addins = { "mango" }, toppings = { "mango_pearls", "cream_foam" },
		unlockLevel = 8, unlockCost = 520, baseReward = 32, lid = "#FFD98A",
		description = "Mango green tea under a fluffy cloud.", hint = "Green tea + mango + popping mango boba + cloud foam." },
	{ id = "blueberry_cloud_tea", name = "Blueberry Matcha", tier = "advanced", tea = "matcha", addins = { "milk", "blueberry" }, toppings = { "cream_foam" },
		unlockLevel = 8, unlockCost = 540, baseReward = 32, lid = "#7D8FD6",
		description = "Blueberry and matcha under a cloud. Very photogenic.", hint = "Matcha + milk + blueberry + cloud foam." },
	{ id = "caramel_pudding_milk_tea", name = "Caramel Pudding Milk Tea", tier = "advanced", tea = "black_tea", addins = { "milk", "caramel" }, toppings = { "pudding" },
		unlockLevel = 9, unlockCost = 600, baseReward = 34, lid = "#C47F3A",
		description = "Buttery caramel milk tea with a wobbly pudding.", hint = "Black tea + milk + caramel + egg pudding." },
	{ id = "sakura_strawberry_tea", name = "Sakura Strawberry Tea", tier = "advanced", tea = "jasmine_tea", addins = { "sakura", "strawberry" }, toppings = { "strawberry_pearls" },
		unlockLevel = 9, unlockCost = 620, baseReward = 34, lid = "#F7C6D4",
		description = "Cherry blossom and strawberry on jasmine.", hint = "Jasmine tea + sakura + strawberry + popping strawberry boba." },
	{ id = "golden_honey_milk_tea", name = "Golden Honey Milk Tea", tier = "advanced", tea = "oolong_tea", addins = { "milk", "honey" }, toppings = { "golden_pearls" },
		unlockLevel = 10, unlockCost = 680, baseReward = 36, lid = "#E9B44C",
		description = "Roasty oolong, honey and shimmering golden pearls.", hint = "Oolong + milk + honey + golden pearls." },
	{ id = "rainbow_pearl_tea", name = "Galaxy Fruit Tea", tier = "advanced", tea = "jasmine_tea", addins = { "strawberry", "blueberry" }, toppings = { "crystal_boba", "strawberry_pearls", "rainbow_jelly" },
		unlockLevel = 10, unlockCost = 720, baseReward = 38, lid = "#5B4C9A",
		description = "Swirly purple-pink with sparkles. Out of this world.", hint = "Jasmine + strawberry + blueberry + crystal boba + popping strawberry + rainbow jelly." },

	-- Signature (secret): discovered by experimenting at your own shop. No purchase, no randomness.
	{ id = "strawberry_cloud", name = "Strawberry Dream", tier = "signature", addins = { "milk", "strawberry" }, toppings = { "cream_foam" },
		unlockLevel = 2, unlockCost = 0, baseReward = 24, hidden = true, discoveryReward = 60, lid = "#F4B8C8",
		description = "Strawberry milk wearing a fluffy hat.", hint = "Strawberry milk with no tea... and something cloudy on top." },
	{ id = "golden_mango", name = "Golden Mango", tier = "signature", tea = "oolong_tea", addins = { "milk", "mango" }, toppings = { "pudding" },
		unlockLevel = 6, unlockCost = 0, baseReward = 32, hidden = true, discoveryReward = 90, lid = "#F2C14E",
		description = "Toasty oolong, mango cream and golden pudding.", hint = "A golden pudding loves mango and a roasty tea." },
	{ id = "midnight_taro", name = "Midnight Taro", tier = "signature", tea = "black_tea", addins = { "taro", "chocolate" }, toppings = { "grass_jelly" },
		unlockLevel = 6, unlockCost = 0, baseReward = 34, hidden = true, discoveryReward = 100, lid = "#4B3F72",
		description = "Taro and cocoa under a starless sky.", hint = "Purple + chocolate + the darkest jelly, on black tea." },
	{ id = "moonlight_matcha", name = "Moonlight Matcha", tier = "signature", tea = "matcha", addins = { "oat_milk", "vanilla" }, toppings = { "crystal_boba" },
		unlockLevel = 7, unlockCost = 0, baseReward = 36, hidden = true, discoveryReward = 110, lid = "#DDE8C8",
		description = "Pale matcha with vanilla and glowing crystal pearls.", hint = "Matcha with a grainy milk, a sweet bean flavor and pearls you can see through." },
	{ id = "sunset_pearl", name = "Sunset Pearl", tier = "signature", tea = "thai_tea", addins = { "mango", "peach" }, toppings = { "golden_pearls", "strawberry_pearls" },
		unlockLevel = 8, unlockCost = 0, baseReward = 38, hidden = true, discoveryReward = 120, lid = "#F28C5B",
		description = "Orange, peach and pink, like the sky at closing time.", hint = "An orange tea, two sunny fruits, gold and red pearls." },
	{ id = "cloud_nine", name = "Cloud Nine", tier = "signature", tea = "oolong_tea", addins = { "oat_milk", "honey" }, toppings = { "cheese_foam", "red_bean" },
		unlockLevel = 9, unlockCost = 0, baseReward = 40, hidden = true, discoveryReward = 130, lid = "#F1E4D0",
		description = "Honey oat oolong with beans and a savoury cloud.", hint = "Roasty tea, grainy milk, something bees make, beans and a cheesy cloud." },
}

local byId: { [string]: Recipe } = {}
for _, r in list do
	assert(byId[r.id] == nil, "duplicate recipe id " .. r.id)
	byId[r.id] = r
end

-- Recipe book sections, in display order.
local tiers = {
	{ id = "starter", name = "Starter", icon = "🌱" },
	{ id = "intermediate", name = "Intermediate", icon = "🍃" },
	{ id = "advanced", name = "Advanced", icon = "🌟" },
	{ id = "signature", name = "Signature", icon = "👑" },
}

return {
	List = list,
	Tiers = tiers,
	ById = byId,
	StarterIds = { "classic_milk_tea", "brown_sugar_boba", "strawberry_milk_tea" },
	TutorialRecipeId = "classic_milk_tea",
}
