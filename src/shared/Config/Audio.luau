--!strict
-- Audio registry. Every ID below comes from Roblox's licensed Creator Store library, uploaded by
-- Roblox's official partner accounts (checked via the toolbox API on 2026-12-04):
--   SFX   → "ProSoundEffects" (user 7462895450)   Music → "APMOfficial" (user 7462718749)
-- These are free to use in Roblox experiences. Do NOT add random user uploads (many are ripped
-- from other games). Each file was downloaded and measured; volumes are normalised from the
-- measured loudness. Nobody has LISTENED to them yet — confirm the feel in Studio
-- (docs/ASSET_REGISTRY.md has the full table and how to swap a sound).
-- Empty id = silently skipped. start/length (seconds) play only part of a longer file.

export type SoundDef = { id: string, volume: number, pitchJitter: number?, start: number?, length: number?, title: string? }

local function a(n: number): string
	return "rbxassetid://" .. n
end

return {
	-- Shop playlist: shuffled, one track after another. Warm/whimsical + lo-fi instrumentals.
	Music = {
		{ id = a(9046598930), volume = 0.37, title = "Watching the Garden Grow (a)" },
		{ id = a(9047104336), volume = 0.19, title = "Sunday In Bed" },
		{ id = a(9046599262), volume = 0.40, title = "Pizzicato Spritz (a)" },
		{ id = a(9046864489), volume = 0.26, title = "Violet Clouds" },
		{ id = a(9046598523), volume = 0.49, title = "Playful Pirouettes (a)" },
		{ id = a(9047105702), volume = 0.22, title = "Light Dreamer" },
	} :: { SoundDef },
	Ambience = {
		birds_wind = { id = a(9116971178), volume = 0.19, title = "Morning Forest Birds 3" },
		-- Not played yet (reserved for an in-shop ambience layer).
		cafe_murmur = { id = a(9112862817), volume = 0.25, title = "Restaurant Ambience 4" },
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
	} :: { [string]: SoundDef },
}
