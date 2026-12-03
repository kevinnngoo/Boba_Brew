--!strict
-- Persistent player data with session locking, schema migration, retries, autosave and
-- graceful shutdown. Never overwrites saved data with defaults after a failed load.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local DataSchema = require(Shared.Logic.DataSchema)

local PlayerDataService = {}

-- Separate stores for Studio testing vs. live servers, so Studio tests never touch real saves.
local STORE_NAME = if RunService:IsStudio() then "BobaBrew_Studio_v1" else "BobaBrew_Live_v1"
local LOCK_TIMEOUT = 5 * 60 -- stale-lock threshold (crashed server); autosave refreshes every 90s
local AUTOSAVE_SECONDS = 90
local MAX_RETRIES = 5

type Entry = { data: { [string]: any }, loaded: boolean, canSave: boolean, dirty: boolean, saving: boolean }

local entries: { [Player]: Entry } = {}
local loadedSignal = Instance.new("BindableEvent")
local store: DataStore? = nil
local memoryOnly = false

local function key(player: Player): string
	return "player_" .. player.UserId
end

local function retry<T>(fn: () -> T): (boolean, any)
	local lastErr
	for attempt = 1, MAX_RETRIES do
		local ok, res = pcall(fn)
		if ok then
			return true, res
		end
		lastErr = res
		task.wait(math.min(2 ^ attempt, 15))
	end
	return false, lastErr
end

local function load(player: Player)
	if memoryOnly or store == nil then
		entries[player] = { data = DataSchema.migrate(nil), loaded = true, canSave = false, dirty = false, saving = false }
		return true
	end
	local ds = store :: DataStore
	local result: { [string]: any }? = nil
	local lockedOut = false
	for attempt = 1, MAX_RETRIES do
		lockedOut = false
		local ok, err = pcall(function()
			ds:UpdateAsync(key(player), function(old: any)
				old = if typeof(old) == "table" then old else {}
				if not DataSchema.canAcquireLock(old.__lock, game.JobId, os.time(), LOCK_TIMEOUT) then
					lockedOut = true
					return nil -- abort write; another server still owns this session
				end
				old.__lock = { jobId = game.JobId, time = os.time() }
				result = old
				return old
			end)
		end)
		if ok and result then
			break
		end
		if not ok then
			warn("[PlayerData] load error for", player.UserId, err)
		end
		task.wait(if lockedOut then 4 else 2 ^ attempt)
	end
	if not result then
		return false, if lockedOut then "locked" else "error"
	end
	if not player.Parent then
		-- Left while loading: release the lock we just took so other servers can load them.
		pcall(function()
			ds:UpdateAsync(key(player), function(old: any)
				if typeof(old) == "table" and old.__lock and old.__lock.jobId == game.JobId then
					old.__lock = nil
					return old
				end
				return nil
			end)
		end)
		return false, "left"
	end
	local data = DataSchema.migrate(result)
	local fromFuture = data.__fromFuture == true
	entries[player] = { data = data, loaded = true, canSave = not fromFuture, dirty = false, saving = false }
	return true
end

local function save(player: Player, release: boolean): boolean
	local entry = entries[player]
	if not entry or not entry.loaded or not entry.canSave or memoryOnly or store == nil then
		return false
	end
	if entry.saving then
		-- wait for the in-flight save, then save again so the latest data lands
		while entry.saving do
			task.wait(0.1)
		end
	end
	entry.saving = true
	local ds = store :: DataStore
	local ok, err = retry(function()
		return ds:UpdateAsync(key(player), function(old: any)
			local lock = typeof(old) == "table" and old.__lock
			if lock and lock.jobId ~= game.JobId and os.time() - (lock.time or 0) < LOCK_TIMEOUT then
				warn("[PlayerData] lock owned by another server; refusing to overwrite", player.UserId)
				return nil
			end
			local out = table.clone(entry.data)
			out.__lock = if release then nil else { jobId = game.JobId, time = os.time() }
			out.__fromFuture = nil
			return out
		end)
	end)
	entry.saving = false
	if not ok then
		warn("[PlayerData] save failed for", player.UserId, err)
		return false
	end
	entry.dirty = false
	return true
end

function PlayerDataService.Init()
	local ok, res = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = res
	else
		warn("[PlayerData] DataStores unavailable; using memory-only data (progress will NOT save).", res)
		memoryOnly = true
	end
	if RunService:IsStudio() then
		-- In Studio without "Enable Studio Access to API Services", calls fail. Detect early.
		local probe = pcall(function()
			(store :: DataStore):GetAsync("__probe")
		end)
		if not probe then
			warn("[PlayerData] Studio API access is off: memory-only mode. Enable it in Game Settings > Security to test saving.")
			memoryOnly = true
		end
	end
end

function PlayerDataService.Start()
	local function onJoin(player: Player)
		local ok, reason = load(player)
		if ok then
			loadedSignal:Fire(player)
		elseif player.Parent then
			player:Kick(if reason == "locked"
				then "Your boba shop is still saving from your last visit. Please rejoin in a minute!"
				else "We couldn't load your boba shop safely, so nothing was changed. Please rejoin!")
		end
	end
	Players.PlayerAdded:Connect(onJoin)
	for _, p in Players:GetPlayers() do
		task.spawn(onJoin, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		local e = entries[player]
		local joined = player:GetAttribute("BobaJoinedAt")
		if e and typeof(joined) == "number" then
			e.data.stats.playSeconds += math.floor(os.clock() - joined)
		end
		save(player, true)
		entries[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			for player in entries do
				task.spawn(save, player, false)
			end
		end
	end)
	game:BindToClose(function()
		local pending = 0
		for player in entries do
			pending += 1
			task.spawn(function()
				save(player, true)
				pending -= 1
			end)
		end
		local t = os.clock()
		while pending > 0 and os.clock() - t < 25 do
			task.wait(0.1)
		end
	end)
end

function PlayerDataService.get(player: Player): { [string]: any }?
	local e = entries[player]
	return e and e.loaded and e.data or nil
end

function PlayerDataService.markDirty(player: Player)
	local e = entries[player]
	if e then
		e.dirty = true
	end
end

-- Save immediately (e.g. after a purchase receipt). Returns success.
function PlayerDataService.saveNow(player: Player): boolean
	return save(player, false)
end

function PlayerDataService.isMemoryOnly(): boolean
	return memoryOnly
end

-- Fires (player) once their data is ready. Also invoke for players already loaded.
function PlayerDataService.onLoaded(fn: (Player) -> ())
	loadedSignal.Event:Connect(fn)
	for player, e in entries do
		if e.loaded then
			task.spawn(fn, player)
		end
	end
end

return PlayerDataService
