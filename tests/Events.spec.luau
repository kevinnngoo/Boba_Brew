local T = require("tests/TestKit")
local EventLogic = require("src/shared/Logic/EventLogic")
local Events = require("src/shared/Config/Events")

local function ctx(now, active, level, done)
	return { now = now, active = active, level = level or 3, tutorialDone = done ~= false, rand = function() return 0.5 end }
end

T.describe("Café events (rush hour)", function()
	T.it("config: rush hour is the only enabled event, tier-scaled and gentle", function()
		local enabled = 0
		for _, e in Events.List do
			if e.enabled then
				enabled += 1
				T.eq(e.id, "rush_hour")
				T.truthy(e.duration <= 180, "short")
				T.eq(#e.byTier, 3)
				for i, m in e.byTier do
					T.truthy(m.spawnDelayMult >= 0.4 and m.spawnDelayMult < 1, "faster arrivals but not frantic")
					T.truthy(m.coinBonus > 0 and m.coinBonus <= 0.3, "modest bonus")
					if i > 1 then
						T.truthy(m.spawnDelayMult <= e.byTier[i - 1].spawnDelayMult, "busier at bigger tiers")
					end
				end
			end
		end
		T.eq(enabled, 1)
	end)

	T.it("only ACTIVE play counts; never during the tutorial or below the level", function()
		local st = EventLogic.new(Events)
		local now = 0
		for _ = 1, Events.FirstAfter * 3 do
			now += 1
			T.eq(EventLogic.tick(Events, st, 1, ctx(now, false)), nil, "idle never starts")
		end
		T.eq(st.played, 0)
		for _ = 1, Events.FirstAfter * 2 do
			now += 1
			T.eq(EventLogic.tick(Events, st, 1, ctx(now, true, 3, false)), nil, "tutorial never starts")
		end
		for _ = 1, Events.FirstAfter * 2 do
			now += 1
			EventLogic.tick(Events, st, 1, ctx(now, true, 1))
		end
		T.eq(st.active, nil, "Lv1 never starts")
	end)

	T.it("starts after FirstAfter active seconds, ends on time, schedules the next", function()
		local st = EventLogic.new(Events)
		local now, started = 0, nil
		for i = 1, Events.FirstAfter + 5 do
			now += 1
			if EventLogic.tick(Events, st, 1, ctx(now, true)) == "start" then
				started = i
				break
			end
		end
		T.eq(started, Events.FirstAfter)
		T.eq(st.active, "rush_hour")
		local view = EventLogic.view(Events, st, now + 10, 2)
		T.eq(view.left, 110)
		T.eq(view.coinBonus, 0.25)
		EventLogic.record(st, 5)
		EventLogic.record(st, 3)
		-- Going idle mid-rush does not freeze it: it ends on the clock.
		T.eq(EventLogic.tick(Events, st, 1, ctx(now + 60, false)), nil)
		T.eq(EventLogic.tick(Events, st, 1, ctx(now + 120, false)), "end")
		T.eq(st.active, nil)
		T.eq(st.last.served, 2)
		T.eq(st.last.bonus, 8)
		local b = Events.Between
		T.truthy(st.nextAt - st.played >= b[1] and st.nextAt - st.played <= b[2], "next within Between")
		EventLogic.record(st, 5)
		T.eq(st.served, 2, "no counting outside an event")
		T.eq(EventLogic.view(Events, st, now, 1), nil)
	end)

	T.it("mods follow the shop tier; nothing when no event", function()
		local st = EventLogic.new(Events)
		T.eq(next(EventLogic.mods(Events, st, 1)), nil)
		T.eq(next(EventLogic.mods(Events, nil, 1)), nil)
		EventLogic.start(st, EventLogic.find(Events, "rush_hour"), 0)
		T.eq(EventLogic.mods(Events, st, 1).extraLine, 0, "tiny stand: no extra queue")
		T.eq(EventLogic.mods(Events, st, 3).helperWorkMult, 0.7, "café: staff help faster")
		T.eq(EventLogic.mods(Events, st, 9).coinBonus, 0.3, "tier clamps")
	end)

	T.it("disabled designs are never picked", function()
		local fake = { FirstAfter = 1, Between = { 5, 5 }, List = { { id = "x", enabled = false, duration = 5, byTier = { {} } } } }
		local st = EventLogic.new(fake)
		for i = 1, 20 do
			EventLogic.tick(fake, st, 1, ctx(i, true))
		end
		T.eq(st.active, nil)
	end)
end)
