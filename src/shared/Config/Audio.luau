--!strict
-- Audio registry. Every ID below comes from Roblox's licensed Creator Store library, uploaded by
-- Roblox's official partner accounts (checked via the toolbox API on 2026-12-04):
--   SFX   → "ProSoundEffects" (user 7462895450)   Music → "APMOfficial" (user 7462718749)
-- These are free to use in Roblox experiences. Do NOT add random user uploads (many are ripped
-- from other games). Each file was downloaded and measured; volumes are normalised from the
-- measured loudness. Nobody has LISTENED to them yet — confirm the feel in Studio
-- (docs/AUDIO_ASSETS.md has the full table and how to swap a sound).
-- Empty id = silently skipped. start/length (seconds) play only part of a longer file.

export type SoundDef = { id: string, volume: number, pitchJitter: number?, start: number?, length: number?, title: string?, mood: string? }

-- Which ingredient style makes which sound (StationPanel).
local StyleSfx = { milk = "milk_pour", streak = "syrup_drip", layer = "plop", bead = "pearls_drop", jelly = "plop", foam = "foam" }

local function a(n: number): string
	return "rbxassetid://" .. n
end

return {
	StyleSfx = StyleSfx,
	-- Shop playlist: shuffled, one track after another. Warm/whimsical + lo-fi instrumentals.
	Music = {
		{ id = a(9046598930), volume = 0.37, title = "Watching the Garden Grow (a)" },
		{ id = a(9047104336), volume = 0.19, title = "Sunday In Bed" },
		{ id = a(9046599262), volume = 0.40, title = "Pizzicato Spritz (a)", mood = "upbeat" }, -- also rush hour
		{ id = a(9046864489), volume = 0.26, title = "Violet Clouds" },
		{ id = a(9046598523), volume = 0.49, title = "Playful Pirouettes (a)", mood = "upbeat" }, -- also rush hour
		{ id = a(9047105702), volume = 0.22, title = "Light Dreamer" },
		-- 0.6.0 additions (APMOfficial, measured 2026-12-20; "Bed Version" = no lead melody/vocals).
		{ id = a(9046862941), volume = 0.25, title = "Sunset Chill (Bed Version)", mood = "lofi" },
		{ id = a(9046863235), volume = 0.26, title = "Mellow Mind (Bed Version)", mood = "lofi" },
		{ id = a(9046865270), volume = 0.23, title = "Glowing Light (Bed Version)", mood = "lofi" },
		{ id = a(9046884738), volume = 0.34, title = "Gentle Kindness - Piano Only", mood = "piano" },
		{ id = a(9046644321), volume = 0.90, title = "Solo Piano - Gentle Rain - Remastered", mood = "rain" },
		{ id = a(1843270336), volume = 0.36, title = "Jazz cafe", mood = "night" },
	} :: { SoundDef },
	-- Looping beds, crossfaded by AudioController.setAmbience (Ambience volume slider).
	Ambience = {
		birds_wind = { id = a(9116971178), volume = 0.19, title = "Morning Forest Birds 3" }, -- daytime, no rain
		cafe_murmur = { id = a(9112754728), volume = 0.16, title = "Cafe Crowd 1" }, -- while customers are in your café
		rain_window = { id = a(9112856394), volume = 0.55, title = "Rain On Window 1" }, -- during rain
	} :: { [string]: SoundDef },
	Sfx = {
		ui_click = { id = a(9119717529), volume = 0.33, pitchJitter = 0.05 }, -- Switch Click Toggle Button 1
		ui_open = { id = a(9119669065), volume = 0.28 }, -- Suction Pop 4
		cup_place = { id = a(9117477790), volume = 1.14, pitchJitter = 0.08 }, -- Plastic Cup 2
		pour = { id = a(9119952462), volume = 0.40, pitchJitter = 0.05, start = 0.2, length = 0.85 }, -- Tea Pot Pour 3
		kettle_bubble = { id = a(9120500629), volume = 0.6, start = 8, length = 2.5 }, -- Water Boil 1
		pearls_drop = { id = a(9114185957), volume = 1.5, pitchJitter = 0.1 }, -- Dropping Beads 4
		ice_rattle = { id = a(9125610927), volume = 0.61, pitchJitter = 0.1 }, -- Ice Cubes Drop Few At A Time
		shake = { id = a(9114862833), volume = 0.21, pitchJitter = 0.1, start = 0.2, length = 0.9 }, -- Ice Cube Pour 2
		seal_click = { id = a(9113650981), volume = 1.43 }, -- Button Push 1
		straw_pop = { id = a(9119669074), volume = 0.38, pitchJitter = 0.05 }, -- Suction Pop 5
		coins = { id = a(9113728625), volume = 0.56, pitchJitter = 0.05 }, -- Cash Register 1
		happy_customer = { id = a(9126073001), volume = 0.71, start = 0.1, length = 1.05 }, -- Synth Sparkle Bell Ding
		recipe_discovered = { id = a(9119447936), volume = 1.5, start = 0.3, length = 3.5 }, -- Sparkle Bell Tree Wind Chimes 1
		upgrade = { id = a(9114058586), volume = 0.84, start = 0.15, length = 1.8 }, -- Desk Bell Counter Service 7
		perfect = { id = a(9125635426), volume = 0.37, start = 0.05, length = 2.2 }, -- Magical Exit Sparkling Chimes
		gentle_oops = { id = a(9120222027), volume = 0.24 }, -- Toy Squeak 1
		-- 0.6.0: one sound per ingredient type, café life and milestones (ProSoundEffects / APMOfficial).
		milk_pour = { id = a(9117865022), volume = 1.6, pitchJitter = 0.05, start = 0.2, length = 1.3 }, -- Pour Milk Various Pours 1
		syrup_drip = { id = a(9120510291), volume = 2.5, pitchJitter = 0.12 }, -- Water Drip Cu Single Drips 11
		plop = { id = a(9120544295), volume = 2.2, pitchJitter = 0.12 }, -- Water Drips Water Plops Into Plastic Tray 1
		foam = { id = a(9120667917), volume = 0.22, start = 0.2, length = 1.2 }, -- Whip Cream 3
		door_chime = { id = a(9119081659), volume = 0.45, start = 0.1, length = 2.6 }, -- Shop Door Bell Small Ceramic Teapot 1
		tip_coins = { id = a(9113726620), volume = 0.2, pitchJitter = 0.06 }, -- Cash Drop 7
		book_open = { id = a(9118835414), volume = 0.6, start = 0.25 }, -- Scrapbook Open And Turn Pages 2
		furniture_place = { id = a(9119912427), volume = 0.25, pitchJitter = 0.08 }, -- Table Impact Drop Leg On Wood Table 1
		mastery = { id = a(1841499238), volume = 0.3, length = 4 }, -- Shimmer Sting (APMOfficial)
		recipe_learned = { id = a(9045488605), volume = 0.5, length = 3 }, -- Lullaby (sting c) (APMOfficial)
	} :: { [string]: SoundDef },
}
