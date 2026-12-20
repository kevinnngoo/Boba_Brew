--!strict
-- v0.7 staff. Hired once with coins (no wages, so nothing ever drains a kid's savings).
-- effect keys are summed by EmployeeLogic.effect and read by ShopSession/services:
--   patience (seconds), tip (coins on 2+ star drinks), seatTip (coins when a seated guest finishes),
--   helper (1 = makes starter drinks for the next customer in line, only while the owner is busy).
-- look = NPC colours (same fields as Config/Customers). lines = speech bubbles.

return {
	List = {
		{
			id = "cashier",
			name = "Cashier",
			npcName = "Mika",
			icon = "🧾",
			cost = 180,
			unlockLevel = 3,
			tier = 2,
			post = "register",
			description = "Greets every customer at the register. +45s patience and +1 tip on happy drinks.",
			effect = { patience = 45, tip = 1 },
			look = { skin = "#F1C9A5", shirt = "#F48FA8", hair = "#3B2A22", accessory = "bow" },
			lines = {
				greet = { "Hi hi! Welcome in!", "Welcome to the shop!", "Ooh, good choice!", "Your drink is coming right up!" },
				hired = { "Yay! I'll take care of the register!" },
			},
		},
		{
			id = "server",
			name = "Server",
			npcName = "Theo",
			icon = "🍽️",
			cost = 400,
			unlockLevel = 4,
			tier = 2,
			post = "patio",
			description = "Checks on seated guests. Each guest who finishes their drink at a table leaves a 2 coin tip.",
			effect = { seatTip = 2 },
			look = { skin = "#C68B62", shirt = "#B8CBA3", hair = "#1F1A17", accessory = "glasses" },
			lines = {
				visit = { "Thanks for coming!", "Was everything yummy?", "See you next time!", "Have a sweet day!" },
				hired = { "I'll look after the tables!" },
			},
		},
		{
			id = "junior_barista",
			name = "Junior Barista",
			npcName = "Bao",
			icon = "🧋",
			cost = 900,
			unlockLevel = 6,
			tier = 3,
			post = "pickup",
			description = "Makes simple starter drinks for the next guest in line while you work. Only helps while you're busy making drinks too!",
			effect = { helper = 1 },
			look = { skin = "#D9A27A", shirt = "#C5B4E3", hair = "#4A3B35", accessory = "hat" },
			lines = {
				start = { "I'll make yours! One sec!", "Ooh, I know this one!", "Coming right up!" },
				done = { "Here you go! Enjoy!", "Ta-da! Fresh boba!", "All done! Hope you like it!" },
				hired = { "I'm so ready to learn! I'll help with the easy drinks!" },
			},
		},
	},

	-- Junior Barista tuning. Deliberately weaker than playing yourself:
	-- only starter recipes, ~30s a drink, a fixed 2-star cup, under half the coins, no XP/mastery.
	Helper = {
		workSeconds = 30,
		stars = 2,
		coinShare = 0.45,
		activeWindow = 90, -- helps only if the owner did a drink action this recently (anti-AFK)
		restSeconds = 4, -- pause between drinks
	},
}
