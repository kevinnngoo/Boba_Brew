local T = require("tests/TestKit")
local Weather = require("src/shared/Logic/Weather")
local A = require("src/shared/Config/Atmosphere")

T.describe("Weather", function()
	T.it("day runs 07:00 → 18:00 over DayShare, then night wraps back to 07:00", function()
		T.eq(Weather.clockAt(0, A), 7)
		T.near(Weather.clockAt(A.DayLength * A.DayShare, A), 18, 1e-6)
		T.near(Weather.clockAt(A.DayLength * 0.999, A), 7, 0.1)
		T.eq(Weather.clockAt(A.DayLength, A), 7) -- cycle repeats
		local last = -1
		for k = 0, 99 do
			local h = Weather.clockAt(A.DayLength * A.DayShare * k / 100, A)
			T.truthy(h > last); last = h
		end
	end)
	T.it("night flag + soft lamp ramp", function()
		T.eq(Weather.isNight(12, A), false); T.eq(Weather.isNight(21, A), true); T.eq(Weather.isNight(3, A), true)
		T.eq(Weather.nightAmount(12, A), 0); T.eq(Weather.nightAmount(23, A), 1); T.eq(Weather.nightAmount(2, A), 1)
		local dusk = Weather.nightAmount(A.NightFrom - 0.5, A)
		T.truthy(dusk > 0 and dusk < 1)
	end)
	T.it("night is a short, cozy part of the cycle (≤ 30%)", function()
		local n = 0
		for k = 0, 999 do if Weather.at(A.DayLength * k / 1000, A).night then n += 1 end end
		T.truthy(n > 150 and n <= 300, "night share " .. n / 10 .. "%")
	end)
	T.it("rain: deterministic, about RainChance of windows, fades at the edges", function()
		local rainy = 0
		for w = 0, 399 do
			local mid = (w + 0.5) * A.RainWindow
			local r = Weather.rainAt(mid, A)
			T.eq(r, Weather.rainAt(mid, A))
			if r > 0 then
				rainy += 1
				T.eq(r, 1)
				T.truthy(Weather.rainAt(w * A.RainWindow + 1, A) < 0.1, "fades in")
			end
		end
		T.truthy(rainy > 60 and rainy < 140, "rainy windows " .. rainy .. "/400")
	end)
end)
