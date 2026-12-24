--!strict
-- v0.7 staff. Hired once with coins (no wages, so nothing ever drains a kid's savings).
-- effect keys are summed by EmployeeLogic.effect and read by ShopSession/services:
--   patience (seconds), tip (coins on 2+ star drinks), seatTip (coins when a seated guest finishes),
--   helper (1 = makes starter drinks for the next customer in line, only while the owner is busy).
-- look = NPC colours (same fields as Config/Customers) + apron colour, apron badge and props.
-- lines = speech bubbles. workLabel = what data.staffWork[id] counts (shown on the staff card).
--
-- Employee mastery (designed, NOT active yet — see docs/EMPLOYEES.md): five levels earned from
-- data.staffWork[id]. Work is counted from 0.7.0 on, so turning mastery on later is retroactive.
-- Levels below are for display/planning only; no code reads them for rewards yet.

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
			look = { skin = "#F1C9A5", shirt = "#F48FA8", hair = "#3B2A22", accessory = "bow", apron = "#FBF6EC", badge = "🧾" },
			workLabel = "Guests greeted",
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
			look = { skin = "#C68B62", shirt = "#B8CBA3", hair = "#1F1A17", accessory = "glasses", apron = "#3B2A22", badge = "🍽️", bowtie = true, tray = true },
			workLabel = "Tables visited",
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
			look = { skin = "#D9A27A", shirt = "#C5B4E3", hair = "#4A3B35", accessory = "cap", apron = "#B79BDD", badge = "🧋", shaker = true },
			workLabel = "Drinks made",
			lines = {
				start = { "I'll make yours! One sec!", "Ooh, I know this one!", "Coming right up!" },
				done = { "Here you go! Enjoy!", "Ta-da! Fresh boba!", "All done! Hope you like it!" },
				hired = { "I'm so ready to learn! I'll help with the easy drinks!" },
			},
		},
	},

	MasteryPlan = { 0, 25, 75, 175, 400 }, -- work needed for levels 1..5 (design only)

	-- Junior Barista tuning. Deliberately weaker than playing yourself:
	-- only starter recipes, ~30s a drink, a fixed 2-star cup, under half the coins, no XP/mastery.
	Helper = {
		workSeconds = 30,
		stars = 2,
		coinShare = 0.45,
		-- Anti-AFK: helps only while the owner is in their own café AND did something meaningful this
		-- recently (any drink step, serving, Recipe Lab, decorating, buying/hiring). 0.7.0-rc1: 90 → 120 s
		-- so a player who is decorating or reading the menu isn't punished.
		activeWindow = 120,
		restSeconds = 4, -- pause between drinks
	},
}
