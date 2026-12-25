--!strict
-- 0.7.0 café events. Data-driven: Logic/EventLogic schedules them, EventService applies the mods.
-- Events count ACTIVE play only (the owner busy inside their café), so leaving the game idle never
-- "farms" them, and they never start during the tutorial.
--
-- Only rush hour is enabled in 0.7.0. The disabled entries are designs for later versions: they
-- document the mod keys each would need. EventLogic skips entries with enabled = false.
return {
	-- Seconds of active play before the first event, then between events (random in range).
	FirstAfter = 300,
	Between = { 840, 1140 }, -- 14-19 min: special, not constant (economy sim: ~6 per 2 h of active play)
	List = {
		{
			id = "rush_hour",
			enabled = true,
			name = "Rush Hour",
			icon = "⚡",
			color = "Gold",
			duration = 120,
			minLevel = 2,
			startLine = "Rush hour! Everyone wants boba!",
			endLine = "Phew! Rush hour is over.",
			music = "upbeat", -- AudioController mood while it runs
			-- Scaled to the shop tier so a tiny stand isn't swamped and a café feels busy.
			-- spawnDelayMult: × time between arrivals · extraLine: extra queue spots ·
			-- coinBonus: + share of base coins on every drink · helperWorkMult: × Junior Barista work time.
			byTier = {
				{ spawnDelayMult = 0.6, extraLine = 0, coinBonus = 0.2 },
				{ spawnDelayMult = 0.5, extraLine = 1, coinBonus = 0.25 },
				{ spawnDelayMult = 0.45, extraLine = 1, coinBonus = 0.3, helperWorkMult = 0.7 },
			},
		},
		-- Future designs (not implemented):
		{ id = "matcha_special", enabled = false, name = "Matcha Hour", icon = "🍵", note = "favourite override: matcha recipes, +coins on them" },
		{ id = "student_rush", enabled = false, name = "After-school Rush", icon = "🎒", note = "student archetype weight ×3, small tips" },
		{ id = "vip_visit", enabled = false, name = "VIP Visit", icon = "👑", note = "guarantees the rare guest next; gold carpet" },
		{ id = "rainy_afternoon", enabled = false, name = "Rainy Afternoon", icon = "☔", note = "while raining: warm drinks +coins, slower arrivals" },
		{ id = "mystery_recipe", enabled = false, name = "Mystery Order", icon = "❓", note = "a guest orders a secret by its hint only" },
		{ id = "festival", enabled = false, name = "Boba Festival", icon = "🎪", note = "server-wide, plaza stage, decorations" },
		{ id = "catering", enabled = false, name = "Catering Order", icon = "📦", note = "co-op: 6 drinks for a party, shared reward" },
	},
}
