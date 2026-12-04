--!strict
-- Plays sounds from Config/Audio. Entries with an empty id are skipped silently, so the game
-- still runs if an ID is removed (see docs/ASSET_REGISTRY.md).
local SoundService = game:GetService("SoundService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Audio = require(Shared.Config.Audio)
local Theme = require(script.Parent.Theme)

local AudioController = {}
local musicGroup: SoundGroup
local sfxGroup: SoundGroup
local sfxCache: { [string]: Sound } = {}
local rng = Random.new()

local function group(name: string): SoundGroup
	local g = Instance.new("SoundGroup")
	g.Name = name
	g.Parent = SoundService
	return g
end

function AudioController.init()
	musicGroup = group("BobaMusic")
	sfxGroup = group("BobaSfx")
	Theme.onClick = function()
		AudioController.play("ui_click")
	end
	-- Music: shuffled playlist, next track when one ends.
	local tracks = {}
	for _, def in Audio.Music do
		if def.id ~= "" then
			table.insert(tracks, def)
		end
	end
	if #tracks > 0 then
		local music = Instance.new("Sound")
		music.Name = "Music"
		music.SoundGroup = musicGroup
		music.Parent = SoundService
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
			music.SoundId = def.id
			music.Volume = def.volume
			music:Play()
		end
		music.Ended:Connect(nextTrack)
		nextTrack()
	end
	local amb = Audio.Ambience.birds_wind
	if amb and amb.id ~= "" then
		local s = Instance.new("Sound")
		s.Name = "Ambience"
		s.SoundId = amb.id
		s.Volume = amb.volume
		s.Looped = true
		s.SoundGroup = musicGroup
		s.Parent = SoundService
		s:Play()
	end
end

function AudioController.play(name: string)
	local def = Audio.Sfx[name]
	if not def or def.id == "" then
		return
	end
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
	snd.PlaybackSpeed = 1 + (if def.pitchJitter then rng:NextNumber(-def.pitchJitter, def.pitchJitter) else 0)
	snd.TimePosition = def.start or 0
	snd:Play()
end

function AudioController.setVolumes(music: number, sfx: number)
	if musicGroup then
		musicGroup.Volume = music
		sfxGroup.Volume = sfx
	end
end

return AudioController
