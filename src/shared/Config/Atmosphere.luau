--!strict
-- Day/night and weather tuning for Boba Bay. Read by Logic/Weather (pure) and AtmosphereService.
return {
	-- One full in-game day, in real seconds. Day is long, evening/night are short and cozy.
	DayLength = 20 * 60,
	-- Fraction of the cycle spent in daytime (07:00 → 18:00); the rest runs 18:00 → 07:00.
	DayShare = 0.72,
	DayStart = 7, -- clock hour at phase 0
	DayEnd = 18, -- clock hour where evening starts
	-- Lamps, signs and café windows glow from NightFrom until NightTo.
	NightFrom = 18.2,
	NightTo = 6.6,
	-- Rain: the timeline is cut into windows; each window rains with this chance.
	RainWindow = 6 * 60,
	RainChance = 0.25,
	RainFade = 25, -- seconds to ramp rain in/out at the edges of a window
	-- How a rainy sky changes the lighting (lerped by rain amount 0..1).
	Rain = { Brightness = 0.9, AtmosphereDensity = 0.42, Haze = 1.6 },
	-- Day lighting baseline (matches WorldService.buildLighting).
	Day = { Brightness = 1.6, AtmosphereDensity = 0.3, Haze = 0.4 },
	Night = { Brightness = 0.6, LampBoost = 2.2 },
}
