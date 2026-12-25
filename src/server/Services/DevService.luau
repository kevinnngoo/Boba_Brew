--!strict
-- Studio-only test tools. In a live server IsStudio() is false: no remote is created and nothing
-- here runs, so players can never reach these commands. Studio saves go to the separate
-- BobaBrew_Studio_v1 store, so "Wipe my save" never touches real players' data.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared.Config.Economy)
local Employees = require(Shared.Config.Employees)
local DevCommands = require(Shared.Logic.DevCommands)
local AtmosphereService = require(script.Parent.AtmosphereService)

local Services = script.Parent
local PlayerDataService = require(Services.PlayerDataService)
local OrderService = require(Services.OrderService)
local EmployeeService = require(Services.EmployeeService)
local EventService = require(Services.EventService)

local DevService = {}

function DevService.Init() end

function DevService.Start()
	if not RunService:IsStudio() then
		return
	end
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Dev"
	remote.OnServerInvoke = function(player: Player, cmd: any): (boolean, string)
		if not RunService:IsStudio() or typeof(cmd) ~= "string" then
			return false, "bad_request"
		end
		if cmd == "rain" then
			AtmosphereService.forceRain = if (workspace:GetAttribute("Rain") or 0) > 0 then 0 else 1
			return true, if AtmosphereService.forceRain == 1 then "Rain on" else "Rain off"
		elseif cmd == "night" then
			AtmosphereService.forceClock = if workspace:GetAttribute("Night") then 13 else 21
			return true, if AtmosphereService.forceClock == 21 then "Night" else "Day"
		elseif cmd == "rush" then
			local ok = EventService.startNow(player, "rush_hour")
			return ok, if ok then "Rush hour started" else "An event is already running"
		end
		local data = PlayerDataService.get(player)
		if not data then
			return false, "Data not loaded yet"
		end
		local ok, msg = DevCommands.apply(Economy, data, cmd, Employees)
		if ok then
			PlayerDataService.markDirty(player)
			OrderService.refresh(player)
			EmployeeService.sync(player)
		end
		return ok, msg
	end
	remote.Parent = ReplicatedStorage:WaitForChild("BobaRemotes")
	print("[Boba Barista] Studio test tools enabled (Settings → Studio test tools)")
end

return DevService
