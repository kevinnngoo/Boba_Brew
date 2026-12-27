--!strict
-- 0.7.1 Café Style: the Cozy rating. Decorating now matters: a cozier café earns a small extra tip on
-- good drinks and guests wait a little longer. Points reward VARIETY (different kinds of furniture, a
-- matching theme set, your own paint) more than piling up copies, so there's no "spam 40 stools" trick.
local Cozy = {}

-- Points per placed piece, by furniture category.
Cozy.CategoryPoints = { tables = 3, seating = 2, plants = 3, lighting = 3, rugs = 2, shelves = 3, signs = 2, decor = 4 }
-- Copies of one item that still score (more can be placed, they just add no points).
Cozy.CopiesCount = { seating = 4, default = 2 }
Cozy.VarietyPoints = 3 -- per different category in the café
-- Matching furniture theme: the best set in the café scores once.
Cozy.Sets = { { pieces = 4, points = 8 }, { pieces = 7, points = 16 } }
Cozy.FinishPoints = 2 -- each floor / wall / awning / roof finish you picked yourself
Cozy.FinishKinds = { "floor", "wall", "accent", "roof" }
Cozy.ThemePoints = 3 -- any shop theme other than the starter one
Cozy.CupPoints = 2 -- 0.7.2: any cup design other than the classic clear cup

Cozy.Levels = {
	{ name = "Plain", at = 0, icon = "🪵" },
	{ name = "Cozy", at = 10, icon = "☕" },
	{ name = "Snug", at = 25, icon = "🧸" },
	{ name = "Charming", at = 45, icon = "🌷" },
	{ name = "Dreamy", at = 70, icon = "☁️" },
	{ name = "Legendary", at = 100, icon = "👑" },
}
-- Per level above Plain.
Cozy.TipPerLevel = 1 -- coins added to the tip of every 2-3 star drink
Cozy.PatiencePerLevel = 1.5 -- seconds guests are willing to wait

-- Seated guests sometimes say what they like about your café (favourite category first).
Cozy.RemarkChance = 0.3
Cozy.Remarks = {
	tables = { "Such a nice table to sit at!", "Love the tables here." },
	seating = { "These seats are so comfy!", "I could sit here all day." },
	plants = { "So many lovely plants!", "The plants make it so fresh in here." },
	lighting = { "The lights are so cozy!", "What a warm glow." },
	rugs = { "That rug is adorable!", "Soft rug, happy toes." },
	shelves = { "Cute shelves! So many little things.", "I love the shelves." },
	signs = { "Ha, cute sign!", "I like your sign." },
	decor = { "Wow, look at that decoration!", "This place has so much style!" },
	set = { "Everything matches so nicely!", "Such a pretty theme!" },
	plain = { "Nice drink! This place could use a plant or two.", "Yum! A comfy seat would be nice." },
}

return Cozy
