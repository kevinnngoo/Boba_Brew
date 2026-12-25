--!strict
-- Café event scheduling. Pure: pass the config and the clock in.
-- state = { active: string?, endsAt: number?, played: number, nextAt: number, served: number, bonus: number }
--   played = seconds of ACTIVE play counted so far (owner busy in their own café).
local EventLogic = {}

function EventLogic.find(Events: any, id: string?): any?
	for _, e in Events.List do
		if e.id == id then
			return e
		end
	end
	return nil
end

function EventLogic.new(Events: any): { [string]: any }
	return { active = nil, endsAt = nil, played = 0, nextAt = Events.FirstAfter, served = 0, bonus = 0 }
end

-- The tier's mods for the running event ({} when none).
function EventLogic.mods(Events: any, state: any, tier: number): { [string]: number }
	local e = state and EventLogic.find(Events, state.active)
	if not e then
		return {}
	end
	return e.byTier[math.clamp(tier, 1, #e.byTier)] or {}
end

-- Advance by dt seconds. ctx = { now, active (owner working), level, tutorialDone, rand }.
-- Returns "start" | "end" | nil. Ends on wall time; starts only after enough ACTIVE play.
function EventLogic.tick(Events: any, state: any, dt: number, ctx: any): string?
	if state.active then
		if ctx.now >= state.endsAt then
			local e = EventLogic.find(Events, state.active)
			state.last = { id = state.active, served = state.served, bonus = state.bonus, name = e and e.name }
			state.active, state.endsAt = nil, nil
			local b = Events.Between
			state.nextAt = state.played + b[1] + (b[2] - b[1]) * ctx.rand()
			return "end"
		end
		return nil
	end
	if not ctx.active or not ctx.tutorialDone then
		return nil
	end
	state.played += dt
	if state.played < state.nextAt then
		return nil
	end
	-- Pick an enabled event the player qualifies for (only rush hour in 0.7.0).
	local options = {}
	for _, e in Events.List do
		if e.enabled and ctx.level >= (e.minLevel or 1) then
			table.insert(options, e)
		end
	end
	if #options == 0 then
		state.nextAt = state.played + Events.Between[1]
		return nil
	end
	local e = options[math.clamp(math.floor(ctx.rand() * #options) + 1, 1, #options)]
	EventLogic.start(state, e, ctx.now)
	return "start"
end

function EventLogic.start(state: any, e: any, now: number)
	state.active = e.id
	state.endsAt = now + e.duration
	state.served, state.bonus = 0, 0
end

-- A drink was served during the event (count it for the end-of-event summary).
function EventLogic.record(state: any, bonusCoins: number)
	if state.active then
		state.served += 1
		state.bonus += math.max(0, bonusCoins or 0)
	end
end

-- Client-facing summary of the running event (nil when none).
function EventLogic.view(Events: any, state: any, now: number, tier: number): { [string]: any }?
	local e = state and EventLogic.find(Events, state.active)
	if not e then
		return nil
	end
	local m = EventLogic.mods(Events, state, tier)
	return {
		id = e.id,
		name = e.name,
		icon = e.icon,
		color = e.color,
		left = math.max(0, math.ceil(state.endsAt - now)),
		coinBonus = m.coinBonus or 0,
		served = state.served,
		bonus = state.bonus,
	}
end

return EventLogic
