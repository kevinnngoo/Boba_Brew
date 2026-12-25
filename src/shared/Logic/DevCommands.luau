--!strict
-- Studio-only test shortcuts (give coins, jump a level, tutorial on/off, wipe save).
-- Pure rules; the server wrapper (Services/DevService) only runs them inside Roblox Studio.
local DataSchema = require(script.Parent.DataSchema)
local EconomyLogic = require(script.Parent.EconomyLogic)

local DevCommands = {}

DevCommands.List = {
	{ id = "coins", label = "+1,000 coins" },
	{ id = "levelUp", label = "Level up" },
	{ id = "skipTutorial", label = "Skip tutorial" },
	{ id = "replayTutorial", label = "Replay tutorial" },
	{ id = "reset", label = "Wipe my save" },
	-- World-level (handled by DevService → AtmosphereService, not saved).
	{ id = "rain", label = "Rain on/off" },
	{ id = "night", label = "Day/night" },
	-- 0.7.0: jump straight to a Boba Café with every staff member hired.
	{ id = "staff", label = "Tier 3 + all staff" },
	-- 0.7.0: start rush hour now (handled by DevService → EventService, not saved).
	{ id = "rush", label = "Start rush hour" },
}

-- Mutates `data` in place (the live session keeps a reference to it). Returns ok, message.
function DevCommands.apply(Economy: any, data: { [string]: any }, cmd: string, Employees: any?): (boolean, string)
	if cmd == "staff" then
		if not Employees then
			return false, "No staff config"
		end
		local need = 1
		for _, e in Employees.List do
			need = math.max(need, e.unlockLevel)
		end
		data.xp = math.max(data.xp, Economy.LevelXp[need - 1] or 0)
		data.shopTier = #Economy.ShopTiers
		for _, e in Employees.List do
			data.employees[e.id] = true
		end
		return true, "Boba Café with all staff"
	elseif cmd == "coins" then
		data.coins += 1000
		return true, "+1,000 coins"
	elseif cmd == "levelUp" then
		local level = EconomyLogic.levelForXp(Economy, data.xp)
		local need = Economy.LevelXp[level]
		if not need then
			return false, "Already max level"
		end
		data.xp = need
		return true, "Now level " .. (level + 1)
	elseif cmd == "skipTutorial" then
		data.tutorial.done = true
		data.tutorial.step = 3
		return true, "Tutorial skipped"
	elseif cmd == "replayTutorial" then
		-- The tutorial order only appears for a player who has never served a drink.
		data.tutorial.done = false
		data.tutorial.step = 0
		data.stats.served = 0
		return true, "Tutorial restarts with the next customer"
	elseif cmd == "reset" then
		local lock = data.__lock
		for k in data do
			data[k] = nil
		end
		for k, v in DataSchema.defaults() do
			data[k] = v
		end
		data.__lock = lock
		return true, "Save wiped (Studio data only)"
	end
	return false, "Unknown command"
end

return DevCommands
