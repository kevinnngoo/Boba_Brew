--!strict
-- 0.7.0 plaza: keeps the leaderboard corner up to date with this server's busiest baristas
-- (drinks served, from save data). Server-local only: no global leaderboards or OrderedDataStores yet.
local Players = game:GetService("Players")

local Services = script.Parent
local PlayerDataService = require(Services.PlayerDataService)
local WorldService = require(Services.WorldService)

local PlazaService = {}

local TOP = 5

-- Pure: rows for the board. entries = { { name, served } }.
function PlazaService.rows(entries: { { name: string, served: number } }): string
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
	return "🏆 Top Baristas (this server)\n" .. body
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
			table.insert(entries, { name = p.DisplayName, served = (data.stats.served or 0) + (data.stats.helped or 0) })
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
