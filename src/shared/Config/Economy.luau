--!strict
-- All tunable economy numbers live here. See ECONOMY_BALANCE.md and tools/economy_sim.luau.

return {
	StartingCoins = 0,

	-- Accuracy (0..1) below this means the customer kindly asks for a remake (no coins lost).
	AcceptAccuracy = 0.7,
	-- Quality (0..1, from brew + shake minigames) needed for the bonus star.
	BonusStarQuality = 0.8,
	StarMultiplier = { 0.7, 1.0, 1.3 } :: { number },
	LargeCupBonus = 0.25, -- +25% coins when the order asks for a large cup and you use one
	FirstDrinkBonus = 25,

	XpPerDrinkBase = 10,
	XpPerExtraStar = 5,
	-- Cumulative XP needed to REACH level i+1 (index 1 => level 2).
	LevelXp = { 60, 180, 360, 600, 900, 1300, 1800, 2400, 3100, 3900, 4800, 5800, 6900, 8100 } :: { number },

	-- Customer timing (seconds). Generous by design.
	CustomerPatience = 240,
	CustomerSpawnDelay = { 4, 9 } :: { number }, -- after the previous customer leaves
	TutorialPatience = math.huge,

	-- Anti-exploit minimum durations (server-enforced) for minigames, in seconds.
	MinBrewSeconds = 1.0,
	MinShakeSeconds = 1.2,

	-- Shop upgrades. effect fields are read by services; costs are deliberately "sinks" for coins.
	Upgrades = {
		{ id = "tip_jar", name = "Tip Jar", cost = 80, unlockLevel = 1, icon = "🫙",
			description = "Happy customers (2+ stars) leave a 3 coin tip.", effect = { tip = 3 } },
		{ id = "fairy_lights", name = "Fairy Lights", cost = 150, unlockLevel = 2, icon = "✨",
			description = "Warm string lights for your shop. Pure coziness.", effect = { cosmetic = "fairy_lights" } },
		{ id = "comfy_stools", name = "Comfy Stools", cost = 220, unlockLevel = 2, icon = "🪑",
			description = "Customers wait 60s longer and +1 reputation per perfect drink.", effect = { patience = 60, reputation = 1 } },
		{ id = "pro_kettle", name = "Pro Kettle", cost = 350, unlockLevel = 3, icon = "🫖",
			description = "Bigger perfect-steep zone when brewing.", effect = { brewZone = 0.06 } },
		{ id = "turbo_shaker", name = "Turbo Shaker", cost = 600, unlockLevel = 4, icon = "🍸",
			description = "Bigger sweet spot when shaking.", effect = { shakeZone = 0.06 } },
		{ id = "flower_boxes", name = "Flower Boxes", cost = 300, unlockLevel = 3, icon = "🌸",
			description = "Pink window flower boxes for your storefront.", effect = { cosmetic = "flower_boxes" } },
	},

	-- Shop tiers: physical expansions that change how the shop plays (a savings goal, not a rebirth).
	ShopTiers = {
		{ tier = 1, name = "Little Boba Stand", cost = 0, unlockLevel = 1, queue = 1,
			description = "Your cozy starting stand." },
		{ tier = 2, name = "Neighborhood Boba Shop", cost = 550, unlockLevel = 3, queue = 2,
			description = "A second customer waits in line, plus a sunny patio with more seats." },
	},
}
