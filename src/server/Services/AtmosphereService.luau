--!strict
-- Day/night + gentle rain for Boba Bay. Rules live in Logic/Weather (pure, unit-tested); this
-- service only applies them: Lighting, lamp brightness, and workspace attributes the client
-- reads for rain particles, ambience and music mood ("Clock", "Night", "Rain").
local Lighting = game:GetService("Lighting")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Atmosphere = require(Shared.Config.Atmosphere)
local Weather = require(Shared.Logic.Weather)

local AtmosphereService = {}
-- Studio test overrides (DevService): nil = follow the schedule.
AtmosphereService.forceRain = nil :: number?
AtmosphereService.forceClock = nil :: number?

local lamps: { { light: PointLight, base: number } } = {}
local windows: { { part: BasePart, color: Color3, transparency: number } } = {}
local WARM = Color3.fromRGB(255, 205, 140)
local glowing: boolean? = nil

local function now(): number
	local ok, t = pcall(function()
		return workspace:GetServerTimeNow()
	end)
	return if ok and typeof(t) == "number" then t else os.time()
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

function AtmosphereService.step(t: number)
	local w = Weather.at(t, Atmosphere)
	if AtmosphereService.forceClock then
		w.clock = AtmosphereService.forceClock :: number
		w.night = Weather.isNight(w.clock, Atmosphere)
		w.nightAmount = Weather.nightAmount(w.clock, Atmosphere)
	end
	if AtmosphereService.forceRain then
		w.rain = AtmosphereService.forceRain :: number
	end
	Lighting.ClockTime = w.clock
	local D, R, N = Atmosphere.Day, Atmosphere.Rain, Atmosphere.Night
	local bright = lerp(D.Brightness, R.Brightness, w.rain)
	Lighting.Brightness = lerp(bright, N.Brightness, w.nightAmount)
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		atmo.Density = lerp(D.AtmosphereDensity, R.AtmosphereDensity, w.rain)
		atmo.Haze = lerp(D.Haze, R.Haze, w.rain)
	end
	local boost = lerp(1, N.LampBoost, w.nightAmount)
	AtmosphereService.boost = boost
	for i = #lamps, 1, -1 do
		local l = lamps[i]
		if l.light.Parent == nil then
			table.remove(lamps, i) -- furniture lamp that was moved or stored
		else
			l.light.Brightness = l.base * boost
		end
	end
	-- Café windows glow warm at night (only touched when day/night flips).
	local glow = w.night
	if glow ~= glowing then
		glowing = glow
		for _, wnd in windows do
			wnd.part.Color = if glow then WARM else wnd.color
			wnd.part.Material = if glow then Enum.Material.Neon else Enum.Material.Glass
			wnd.part.Transparency = if glow then 0.35 else wnd.transparency
		end
	end
	workspace:SetAttribute("Clock", math.floor(w.clock * 100 + 0.5) / 100)
	workspace:SetAttribute("Night", w.night)
	workspace:SetAttribute("Rain", math.floor(w.rain * 100 + 0.5) / 100)
	return w
end

AtmosphereService.boost = 1

-- Start night-boosting every tagged lamp under `container` (furniture lamps built later).
function AtmosphereService.track(container: Instance)
	for _, d in container:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("NightGlow") then
			table.insert(windows, { part = d, color = d.Color, transparency = d.Transparency })
		end
		if d:IsA("PointLight") and d:GetAttribute("Lamp") then
			local l = d :: PointLight
			table.insert(lamps, { light = l, base = d:GetAttribute("Lamp") :: number })
			l.Brightness = (d:GetAttribute("Lamp") :: number) * AtmosphereService.boost
		end
	end
end

function AtmosphereService.Init() end

function AtmosphereService.Start()
	-- WorldService has built the town by now; every lamp's PointLight carries its day brightness.
	AtmosphereService.track(workspace)
	AtmosphereService.step(now())
	task.spawn(function()
		while true do
			task.wait(0.5)
			AtmosphereService.step(now())
		end
	end)
end

return AtmosphereService
