--!strict
-- 0.7.0 plaza: keeps the leaderboard corner up to date with this server's busiest baristas
-- (drinks served, from save data). Server-local only: no global leaderboards or OrderedDataStores yet.
local Players = game:GetService("Players")

local Services = script.Parent
local PlayerDataService = require(Services.PlayerDataService)
local WorldService = require(Services.WorldService)
local OrderService = require(Services.OrderService)

local PlazaService = {}

local TOP = 3

-- Pure: rows for the board. entries = { { name, served, cozy?, cozyName? } }.
-- 0.7.1: a second list, "Coziest Cafés", ranks the Cozy rating (decorating), so builders shine too.
function PlazaService.rows(entries: { { name: string, served: number, cozy: number?, cozyName: string? } }): string
	table.sort(entries, function(a, b)
		if a.served ~= b.served then
			return a.served > b.served
		end
		return a.name < b.name
	end)
	local lines = {}
	local medals = { "🥇", "🥈", "🥉" }
	for i = 1, math.min(TOP, #entries) do
		local e = entries[i]
		table.insert(lines, string.format("%s %s · %d drinks", medals[i] or (i .. "."), e.name, e.served))
	end
	local body = if #lines > 0 then table.concat(lines, "\n") else "Serve drinks to get on the board!"
	local cozy = {}
	for _, e in entries do
		if (e.cozy or 0) > 0 then
			table.insert(cozy, e)
		end
	end
	table.sort(cozy, function(a, b)
		if a.cozy ~= b.cozy then
			return (a.cozy :: number) > (b.cozy :: number)
		end
		return a.name < b.name
	end)
	local clines = {}
	for i = 1, math.min(TOP, #cozy) do
		local e = cozy[i]
		table.insert(clines, string.format("%s %s · %s", medals[i] or (i .. "."), e.name, e.cozyName or ""))
	end
	local cbody = if #clines > 0 then table.concat(clines, "\n") else "Decorate your café to get on the board!"
	return "🏆 Top Baristas (this server)\n" .. body .. "\n\n🛋 Coziest Cafés\n" .. cbody
end

function PlazaService.refresh()
	local label = WorldService.leaderboardRows
	if not label then
		return
	end
	local entries = {}
	for _, p in Players:GetPlayers() do
		local data = PlayerDataService.get(p)
		if data then
			local cozy = OrderService.cozyFor(p)
			table.insert(entries, { name = p.DisplayName, served = (data.stats.served or 0) + (data.stats.helped or 0),
				cozy = cozy and cozy.score or 0, cozyName = cozy and (cozy.icon .. " " .. cozy.name) or nil })
		end
	end
	label.Text = PlazaService.rows(entries)
end

function PlazaService.Init() end

function PlazaService.Start()
	task.spawn(function()
		while true do
			pcall(PlazaService.refresh)
			task.wait(15)
		end
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(PlazaService.refresh)
	end)
end

return PlazaService
