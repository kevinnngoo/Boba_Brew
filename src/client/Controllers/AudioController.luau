--!strict
-- Plays sounds from Config/Audio. Entries with an empty id are skipped silently, so the game
-- still runs if an ID is removed (see docs/AUDIO_ASSETS.md).
local SoundService = game:GetService("SoundService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Audio = require(Shared.Config.Audio)
local Theme = require(script.Parent.Theme)

local AudioController = {}
local musicGroup: SoundGroup
local sfxGroup: SoundGroup
local ambienceGroup: SoundGroup
local sfxCache: { [string]: Sound } = {}
local lastPlayed: { [string]: number } = {}
local ambience: { [string]: Sound } = {}
local rng = Random.new()
local TweenService = game:GetService("TweenService")

-- Same sound within this window is skipped (no machine-gun spam from fast taps).
AudioController.MinGap = 0.07
-- Set by Atmosphere ("rain" / "night" / nil); biases the next track pick.
AudioController.mood = nil :: string?
-- Set while a café event runs (rush hour → "upbeat"): the next track always fits it.
AudioController.eventMood = nil :: string?
-- Music crossfade length (seconds).
local FADE = 2

local function group(name: string): SoundGroup
	local existing = SoundService:FindFirstChild(name)
	if existing then
		existing:Destroy()
	end
	local g = Instance.new("SoundGroup")
	g.Name = name
	g.Parent = SoundService
	return g
end

local function fade(s: Sound, to: number, t: number)
	TweenService:Create(s, TweenInfo.new(t, Enum.EasingStyle.Sine), { Volume = to }):Play()
end

function AudioController.init()
	musicGroup = group("BobaMusic")
	sfxGroup = group("BobaSfx")
	ambienceGroup = group("BobaAmbience")
	Theme.onClick = function()
		AudioController.play("ui_click")
	end
	-- Music: shuffled playlist on two Sounds that crossfade, so tracks never cut hard.
	local tracks = {}
	for _, def in Audio.Music do
		if def.id ~= "" then
			table.insert(tracks, def)
		end
	end
	if #tracks > 0 then
		local players = {}
		for k = 1, 2 do
			local m = Instance.new("Sound")
			m.Name = "Music" .. k
			m.SoundGroup = musicGroup
			m.Parent = SoundService
			players[k] = m
		end
		local active = 1
		local order: { number } = {}
		local pos = 0
		local function nextTrack()
			pos += 1
			if pos > #order then
				-- reshuffle, avoiding an immediate repeat of the last track
				local last = order[#order]
				order = {}
				for i = 1, #tracks do
					table.insert(order, i)
				end
				for i = #order, 2, -1 do
					local j = rng:NextInteger(1, i)
					order[i], order[j] = order[j], order[i]
				end
				if #order > 1 and order[1] == last then
					order[1], order[2] = order[2], order[1]
				end
				pos = 1
			end
			local def = tracks[order[pos]]
			-- Rainy/night mood: usually swap in a matching track (piano in the rain, jazz at night).
			local mood = AudioController.eventMood or AudioController.mood
			local chance = if AudioController.eventMood then 1 else 0.6
			if mood and def.mood ~= mood and rng:NextNumber() < chance then
				local fits = {}
				for _, t in tracks do
					if t.mood == mood and t ~= def then table.insert(fits, t) end
				end
				if #fits > 0 then def = fits[rng:NextInteger(1, #fits)] end
			end
			local old = players[active]
			active = 3 - active
			local m = players[active]
			m.SoundId = def.id
			m.Volume = 0
			m.TimePosition = 0
			m:Play()
			fade(m, def.volume, FADE)
			if old.IsPlaying then
				fade(old, 0, FADE)
				task.delay(FADE + 0.1, function()
					if old.Volume < 0.01 then
						old:Stop()
					end
				end)
			end
		end
		AudioController._nextTrack = nextTrack
		-- Start the next track FADE seconds before this one ends.
		task.spawn(function()
			while true do
				task.wait(0.5)
				local m = players[active]
				local len = m.TimeLength
				if (len > 0 and m.TimePosition >= len - FADE) or (not m.IsPlaying and m.TimePosition == 0 and len > 0) then
					nextTrack()
				end
			end
		end)
		for _, m in players do
			m.Ended:Connect(function()
				if m == players[active] then
					nextTrack()
				end
			end)
		end
		nextTrack()
	end
	-- Ambience beds: created now, faded in/out by setAmbience.
	for key, def in Audio.Ambience do
		if def.id ~= "" then
			local s = Instance.new("Sound")
			s.Name = "Ambience_" .. key
			s.SoundId = def.id
			s.Volume = 0
			s.Looped = true
			s.SoundGroup = ambienceGroup
			s.Parent = SoundService
			s:Play()
			ambience[key] = s
		end
	end
	AudioController.setAmbience({ birds_wind = true })
end

-- Which ambience beds should be audible. Missing keys fade out.
function AudioController.setAmbience(on: { [string]: boolean })
	for key, s in ambience do
		local def = Audio.Ambience[key]
		fade(s, if on[key] then def.volume else 0, 2.5)
	end
end

function AudioController.play(name: string, pitch: number?)
	local def = Audio.Sfx[name]
	if not def or def.id == "" then
		return
	end
	local now = os.clock()
	if lastPlayed[name] and now - lastPlayed[name] < AudioController.MinGap then
		return
	end
	lastPlayed[name] = now
	local s = sfxCache[name]
	if not s then
		s = Instance.new("Sound")
		s.SoundId = def.id
		s.Volume = def.volume
		s.SoundGroup = sfxGroup
		if def.start or def.length then
			-- Play only part of a longer file.
			local from = def.start or 0
			s.PlaybackRegionsEnabled = true
			s.PlaybackRegion = NumberRange.new(from, from + (def.length or 600))
		end
		s.Parent = SoundService
		sfxCache[name] = s
	end
	local snd = s :: Sound
	snd.PlaybackSpeed = (pitch or 1) + (if def.pitchJitter then rng:NextNumber(-def.pitchJitter, def.pitchJitter) else 0)
	snd.TimePosition = def.start or 0
	snd:Play()
end

-- Sound for adding an ingredient, by its visual style (milk pours, syrup drips, pearls rattle...).
function AudioController.ingredient(ing: any)
	AudioController.play(Audio.StyleSfx[ing.style or ""] or "pour")
end

-- Café event music: switch to a fitting track now (nil = back to the normal playlist).
function AudioController.eventMusic(mood: string?)
	if AudioController.eventMood == mood then
		return
	end
	AudioController.eventMood = mood
	local nextTrack = (AudioController :: any)._nextTrack
	if nextTrack then
		nextTrack()
	end
end

function AudioController.setVolumes(music: number, sfx: number, amb: number?)
	if musicGroup then
		musicGroup.Volume = music
		sfxGroup.Volume = sfx
		ambienceGroup.Volume = amb or ambienceGroup.Volume
	end
end

return AudioController
