--!strict
-- Save data shape, defaults, migrations and sanitizing. Pure (testable).
local DataSchema = {}

DataSchema.Version = 1

function DataSchema.defaults(): { [string]: any }
	return {
		version = DataSchema.Version,
		coins = 0,
		xp = 0,
		reputation = 0,
		recipes = {}, -- [recipeId] = { learned, discovered, made = n, best = stars, perfect = n, bestTime = s? }
		upgrades = {}, -- [upgradeId] = true
		tutorial = { done = false, step = 0 },
		settings = { music = 0.6, sfx = 0.8, ambience = 0.7, reducedMotion = false },
		stats = { served = 0, perfect = 0, remakes = 0, playSeconds = 0, helped = 0, seatTips = 0 },
		receipts = {}, -- [purchaseId] = unix time (idempotent developer-product grants)
		shopTier = 1,
		cosmetics = { owned = {}, equipped = { theme = "classic" } },
		garden = {},
		collections = {}, -- [recipeTier] = true once every recipe in that book section was served
		special = { day = -1, id = "" }, -- today's daily special (picked once per UTC day)
		-- 0.6.0 café decorating. A starter fern + chair so the first try costs nothing.
		furniture = { owned = { potted_fern = 1, chair_oak = 1 }, placed = {} }, -- placed = { {id,x,z,r} }
		finish = { floor = "theme", wall = "theme", accent = "theme", roof = "theme", apron = "none" },
		cups = { owned = { plain = true }, equipped = "plain" }, -- 0.7.2 cup designs
		menu = { off = {} }, -- 0.7.2 drinks the player took off their menu (new drinks start ON)
		cafeName = "", -- raw text; re-filtered by Roblox TextService every time it is shown
		employees = {}, -- 0.7.0 staff: [employeeId] = true (hired once, no wages)
		journal = {}, -- 0.7.0 [customerId] = { met, served, level } (Logic/Journal)
		hints = {}, -- [secretRecipeId] = true: hint gifted by a Regular
		titles = {}, -- [title] = true (journal Best Friends titles)
		photos = {}, -- [customerId] = true (journal photo)
		staffWork = {}, -- 0.7.0 [employeeId] = work done (greetings / table visits / drinks); feeds future mastery
	}
end

local function deepFill(target: { [any]: any }, template: { [any]: any })
	for k, v in template do
		if target[k] == nil then
			target[k] = if typeof(v) == "table" then table.clone(v) else v
		elseif typeof(v) == "table" and typeof(target[k]) == "table" and next(v) ~= nil then
			deepFill(target[k], v)
		end
	end
end

-- Migrations: index n upgrades data from version n-1 to n. Version 0 = pre-versioned prototype data.
local migrations: { [number]: (data: { [string]: any }) -> () } = {
	[1] = function(data)
		-- Prototype stored `money`; v1 calls it `coins`.
		if data.money ~= nil and data.coins == nil then
			data.coins = data.money
		end
		data.money = nil
	end,
}

-- Returns migrated + reconciled data. Never throws on odd input; unknown keys are kept.
function DataSchema.migrate(raw: any): { [string]: any }
	local data: { [string]: any } = if typeof(raw) == "table" then raw else {}
	local v = if typeof(data.version) == "number" then data.version else 0
	if v > DataSchema.Version then
		-- Data from a NEWER server version. Caller must not overwrite it; flag it.
		data.__fromFuture = true
		return data
	end
	for n = v + 1, DataSchema.Version do
		local m = migrations[n]
		if m then
			m(data)
		end
	end
	data.version = DataSchema.Version
	deepFill(data, DataSchema.defaults())
	DataSchema.sanitize(data)
	return data
end

function DataSchema.sanitize(data: { [string]: any })
	local function nonNegInt(x: any): number
		if typeof(x) ~= "number" or x ~= x or x == math.huge then
			return 0
		end
		return math.max(0, math.floor(x))
	end
	data.coins = nonNegInt(data.coins)
	data.xp = nonNegInt(data.xp)
	data.reputation = nonNegInt(data.reputation)
	data.shopTier = math.max(1, nonNegInt(data.shopTier))
	if typeof(data.employees) ~= "table" then
		data.employees = {}
	end
	for k, v in data.employees do
		if typeof(k) ~= "string" or v ~= true then
			data.employees[k] = nil
		end
	end
	if typeof(data.staffWork) ~= "table" then
		data.staffWork = {}
	end
	for k, v in data.staffWork do
		if typeof(k) ~= "string" then
			data.staffWork[k] = nil
		else
			data.staffWork[k] = nonNegInt(v)
		end
	end
	-- 0.7.0 journal: { met, served, level } per customer; level is capped by Logic/Journal (4 levels).
	local journal = {}
	if typeof(data.journal) == "table" then
		for id, e in data.journal do
			if typeof(id) == "string" and typeof(e) == "table" then
				journal[id] = { met = nonNegInt(e.met), served = nonNegInt(e.served), level = math.min(nonNegInt(e.level), 4) }
			end
		end
	end
	data.journal = journal
	for _, key in { "hints", "titles", "photos" } do
		local clean = {}
		if typeof(data[key]) == "table" then
			for k, v in data[key] do
				if typeof(k) == "string" and v == true then
					clean[k] = true
				end
			end
		end
		data[key] = clean
	end
	-- 0.7.2 cups + menu: string sets only. The server checks ids against config when it uses them.
	local function stringSet(t: any): { [string]: boolean }
		local clean = {}
		if typeof(t) == "table" then
			for k, v in t do
				if typeof(k) == "string" and #k <= 40 and v == true then
					clean[k] = true
				end
			end
		end
		return clean
	end
	local cups = if typeof(data.cups) == "table" then data.cups else {}
	local owned = stringSet(cups.owned)
	owned.plain = true
	local equipped = if typeof(cups.equipped) == "string" and owned[cups.equipped] then cups.equipped else "plain"
	data.cups = { owned = owned, equipped = equipped }
	data.menu = { off = stringSet(if typeof(data.menu) == "table" then data.menu.off else nil) }
	for _, s in { "music", "sfx", "ambience" } do
		local val = data.settings[s]
		data.settings[s] = if typeof(val) == "number" and val == val then math.clamp(val, 0, 1) else 0.7
	end
end

-- Session lock decision. lock = { jobId, time } stored with the data.
-- Can `jobId` take the lock at `now`? Stale locks (older than timeout) may be stolen.
function DataSchema.canAcquireLock(lock: any, jobId: string, now: number, timeout: number): boolean
	if typeof(lock) ~= "table" or lock.jobId == nil then
		return true
	end
	if lock.jobId == jobId then
		return true
	end
	return typeof(lock.time) ~= "number" or now - lock.time > timeout
end

-- Keep only the newest `keep` receipts so the save never grows unbounded.
function DataSchema.trimReceipts(receipts: { [string]: number }, keep: number)
	local arr = {}
	for id, t in receipts do
		table.insert(arr, { id = id, t = t })
	end
	if #arr <= keep then
		return
	end
	table.sort(arr, function(a, b)
		return a.t > b.t
	end)
	for i = keep + 1, #arr do
		receipts[arr[i].id] = nil
	end
end

return DataSchema
