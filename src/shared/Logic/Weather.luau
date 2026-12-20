--!strict
-- Pure day/night + rain schedule. Same inputs → same sky on every server, so friends visiting
-- different servers at the same moment see the same weather. No Roblox APIs.
-- `c` is Config/Atmosphere (passed in, like the other Logic modules).

local Weather = {}

-- Clock hour (0..24) at server time t (seconds).
function Weather.clockAt(t: number, c: any): number
	local phase = (t % c.DayLength) / c.DayLength
	local hour
	if phase < c.DayShare then
		hour = c.DayStart + (c.DayEnd - c.DayStart) * (phase / c.DayShare)
	else
		local nightLen = 24 - (c.DayEnd - c.DayStart)
		hour = c.DayEnd + nightLen * ((phase - c.DayShare) / (1 - c.DayShare))
	end
	return hour % 24
end

function Weather.isNight(clock: number, c: any): boolean
	return clock >= c.NightFrom or clock < c.NightTo
end

-- 0..1 how "night" it is, with a soft 1-hour dusk/dawn ramp (for lamp brightness).
function Weather.nightAmount(clock: number, c: any): number
	local function ramp(x: number) return math.clamp(x, 0, 1) end
	if clock >= c.NightFrom - 1 and clock < 24 then
		return ramp(clock - (c.NightFrom - 1))
	elseif clock < c.NightTo + 1 then
		return ramp((c.NightTo + 1) - clock)
	end
	return 0
end

-- Deterministic 0..1 hash of an integer (no math.random: must match across servers).
local function hash01(n: number): number
	local x = (n * 374761393 + 668265263) % 2147483647
	x = (x * 1103515245 + 12345) % 2147483647
	return x / 2147483647
end
Weather._hash01 = hash01

-- Rain amount 0..1 at time t: whole windows rain or not, with fades at the edges.
function Weather.rainAt(t: number, c: any): number
	local w = math.floor(t / c.RainWindow)
	if hash01(w) >= c.RainChance then
		return 0
	end
	local into = t - w * c.RainWindow
	local edge = math.min(into, c.RainWindow - into)
	return math.clamp(edge / c.RainFade, 0, 1)
end

-- Everything the world needs for one moment.
function Weather.at(t: number, c: any): { clock: number, night: boolean, nightAmount: number, rain: number }
	local clock = Weather.clockAt(t, c)
	return { clock = clock, night = Weather.isNight(clock, c), nightAmount = Weather.nightAmount(clock, c), rain = Weather.rainAt(t, c) }
end

return Weather
