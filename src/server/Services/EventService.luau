--!strict
-- 0.7.0 café events (rush hour). Rules: Logic/EventLogic + Config/Events. This service runs one
-- event clock per player that only advances while the owner is busy in their own café (the same
-- test the Junior Barista uses), applies the tier's mods through OrderService/CustomerService, and
-- tells the client when an event starts and ends. Events are per player and never saved: rejoining
-- simply starts a fresh clock.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Events = require(Shared.Config.Events)
local Economy = require(Shared.Config.Economy)
local EventLogic = require(Shared.Logic.EventLogic)
local EconomyLogic = require(Shared.Logic.EconomyLogic)

local Services = script.Parent
local PlayerDataService = require(Services.PlayerDataService)
local CustomerService = require(Services.CustomerService)
local OrderService = require(Services.OrderService)
local EmployeeService = require(Services.EmployeeService)
local BobaAnalytics = require(Services.BobaAnalytics)

local EventService = {}

local states: { [Player]: any } = {}
local rng = Random.new()

local function tierOf(player: Player): number
	local data = PlayerDataService.get(player)
	return data and data.shopTier or 1
end

local function apply(player: Player)
	local st = states[player]
	local m = EventLogic.mods(Events, st, tierOf(player))
	CustomerService.setRush(player, m.spawnDelayMult or 1, m.extraLine or 0)
end

local function announce(player: Player, kind: string)
	local st = states[player]
	if kind == "start" then
		local e = EventLogic.find(Events, st.active)
		OrderService.fx(player, "event", { kind = "start", view = EventLogic.view(Events, st, os.clock(), tierOf(player)), line = e and e.startLine, music = e and e.music })
		BobaAnalytics.event(player, "EventStart", 1, { event = st.active })
	else
		local e = EventLogic.find(Events, st.last and st.last.id)
		OrderService.fx(player, "event", { kind = "end", summary = st.last, line = e and e.endLine })
		BobaAnalytics.event(player, "EventEnd", st.last and st.last.served or 0, { event = st.last and st.last.id })
		local data = PlayerDataService.get(player)
		if data then
			data.stats.rushes = (data.stats.rushes or 0) + 1
			PlayerDataService.markDirty(player)
		end
	end
	apply(player)
	OrderService.pushState(player)
end

local function tick(player: Player, dt: number)
	local st = states[player]
	local data = PlayerDataService.get(player)
	if not st or not data or not OrderService.getSession(player) then
		return
	end
	local what = EventLogic.tick(Events, st, dt, {
		now = os.clock(),
		active = EmployeeService.ownerWorking(player),
		level = EconomyLogic.levelForXp(Economy, data.xp),
		tutorialDone = data.tutorial.done or (data.stats.served or 0) >= 3,
		rand = function()
			return rng:NextNumber()
		end,
	})
	if what then
		announce(player, what)
	end
end

-- Start an event right now (Studio test tool "rush"). Returns false if one is running.
function EventService.startNow(player: Player, id: string?): boolean
	local st = states[player]
	local e = EventLogic.find(Events, id or "rush_hour")
	if not st or not e or st.active then
		return false
	end
	EventLogic.start(st, e, os.clock())
	announce(player, "start")
	return true
end

function EventService.state(player: Player): any
	return states[player]
end

function EventService.Init() end

function EventService.Start()
	OrderService.modsFor = function(player: Player)
		return EventLogic.mods(Events, states[player], tierOf(player))
	end
	OrderService.eventView = function(player: Player)
		return EventLogic.view(Events, states[player], os.clock(), tierOf(player))
	end
	table.insert(OrderService.joinHooks, function(player: Player)
		states[player] = EventLogic.new(Events)
	end)
	table.insert(OrderService.serveHooks, function(player: Player, result: any)
		local st = states[player]
		if st then
			EventLogic.record(st, result.eventCoins or 0)
		end
	end)
	-- Expanding mid-rush re-applies the new tier's mods.
	table.insert(OrderService.shopHooks, function(player: Player, kind: string)
		if kind == "expand" then
			apply(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			for player in states do
				local ok, err = pcall(tick, player, 1)
				if not ok then
					warn("[EventService] " .. tostring(err))
				end
			end
		end
	end)
end

return EventService
