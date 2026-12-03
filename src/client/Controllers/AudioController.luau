--!strict
-- Plays sounds from Config/Audio. Entries with an empty id are skipped silently, so the game
-- runs without audio until licensed asset IDs are supplied (see docs/ASSET_REGISTRY.md).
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
	local function loop(def: any, name: string)
		if def.id == "" then
			return
		end
		local s = Instance.new("Sound")
		s.Name = name
		s.SoundId = def.id
		s.Volume = def.volume
		s.Looped = true
		s.SoundGroup = musicGroup
		s.Parent = SoundService
		s:Play()
	end
	loop(Audio.Music.cafe_lofi, "Music")
	loop(Audio.Ambience.birds_wind, "Ambience")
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
		s.Parent = SoundService
		sfxCache[name] = s
	end
	local snd = s :: Sound
	snd.PlaybackSpeed = 1 + (if def.pitchJitter then rng:NextNumber(-def.pitchJitter, def.pitchJitter) else 0)
	snd.TimePosition = 0
	snd:Play()
end

function AudioController.setVolumes(music: number, sfx: number)
	if musicGroup then
		musicGroup.Volume = music
		sfxGroup.Volume = sfx
	end
end

return AudioController
