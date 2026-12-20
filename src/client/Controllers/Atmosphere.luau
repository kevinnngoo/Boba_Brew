--!strict
-- Client side of the day/night + rain cycle (server: AtmosphereService sets workspace
-- attributes). Drives rain particles around the camera, which ambience beds are audible,
-- the music mood, and the door chime when a new customer walks in.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Audio = require(Shared.Config.Audio)
local AudioController = require(script.Parent.AudioController)
local Store = require(script.Parent.Store)

local Atmosphere = {}
Atmosphere.RainRate = 260 -- particles/s at full rain (a third of that with reduced motion)

local rainPart: Part
local emitter: ParticleEmitter
local lastOrderId: any = false -- false = no state seen yet (don't chime on join)
local hasOrder = false

local function reduced(): boolean
	local s = Store.state
	return s and s.settings and s.settings.reducedMotion or false
end

-- Which beds play, from the world (rain/night) and the café (customer waiting).
function Atmosphere.beds(rain: number, night: boolean, order: boolean): { [string]: boolean }
	local on: { [string]: boolean } = {}
	if rain >= 0.3 then
		on.rain_window = true
	elseif not night then
		on.birds_wind = true
	end
	if order then
		on.cafe_murmur = true
	end
	return on
end

function Atmosphere.mood(rain: number, night: boolean): string?
	if rain >= 0.3 then
		return "rain"
	elseif night then
		return "night"
	end
	return nil
end

function Atmosphere.refresh()
	local rain = workspace:GetAttribute("Rain") or 0
	local night = workspace:GetAttribute("Night") == true
	AudioController.setAmbience(Atmosphere.beds(rain, night, hasOrder))
	AudioController.mood = Atmosphere.mood(rain, night)
	if emitter then
		emitter.Rate = rain * Atmosphere.RainRate * (if reduced() then 0.33 else 1)
		emitter.Enabled = rain > 0
	end
end

local function buildRain()
	rainPart = Instance.new("Part")
	rainPart.Name = "BobaRain"
	rainPart.Anchored = true
	rainPart.CanCollide = false
	rainPart.CanQuery = false
	rainPart.CanTouch = false
	rainPart.Transparency = 1
	rainPart.Size = Vector3.new(70, 1, 70)
	emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Drops"
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.Speed = NumberRange.new(55, 65)
	emitter.Lifetime = NumberRange.new(0.6, 0.8)
	emitter.Size = NumberSequence.new(0.09)
	emitter.Squash = NumberSequence.new(2.5) -- thin vertical streaks
	emitter.Transparency = NumberSequence.new(0.45)
	emitter.Color = ColorSequence.new(Color3.fromRGB(214, 228, 240))
	emitter.LightEmission = 0.1
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.Parent = rainPart
	rainPart.Parent = workspace
end

function Atmosphere.init()
	buildRain()
	for _, name in { "Rain", "Night" } do
		workspace:GetAttributeChangedSignal(name):Connect(Atmosphere.refresh)
	end
	Store.onChange(function(state)
		local id = state.order and state.order.id or nil
		if lastOrderId ~= false and id ~= nil and id ~= lastOrderId and Audio.Sfx.door_chime then
			AudioController.play("door_chime")
		end
		lastOrderId = id
		if hasOrder ~= (id ~= nil) then
			hasOrder = id ~= nil
			Atmosphere.refresh()
		end
	end)
	-- Keep the rain box over the camera (cheap: one anchored part).
	task.spawn(function()
		while true do
			local cam = workspace.CurrentCamera
			if cam and emitter.Enabled then
				local p = cam.CFrame.Position
				rainPart.CFrame = CFrame.new(p.X, p.Y + 28, p.Z)
			end
			task.wait(0.2)
		end
	end)
	Atmosphere.refresh()
end

return Atmosphere
