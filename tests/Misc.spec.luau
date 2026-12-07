local T = require("tests/TestKit")
local DataSchema = require("src/shared/Logic/DataSchema")
local EconomyLogic = require("src/shared/Logic/EconomyLogic")
local RateLimiter = require("src/shared/Logic/RateLimiter")
local DevCommands = require("src/shared/Logic/DevCommands")
local deps = T.deps()
local Economy = deps.Economy

T.describe("DataSchema", function()
	T.it("defaults for nil / garbage input", function()
		local d = DataSchema.migrate(nil)
		T.eq(d.version, DataSchema.Version); T.eq(d.coins, 0); T.eq(d.tutorial.done, false)
		T.eq(DataSchema.migrate("oops").coins, 0)
	end)
	T.it("migrates v0 prototype data (money -> coins) and keeps progress", function()
		local d = DataSchema.migrate({ money = 321, xp = 50, recipes = { classic_milk_tea = { learned = true, made = 4, best = 2 } } })
		T.eq(d.coins, 321); T.eq(d.money, nil); T.eq(d.xp, 50); T.eq(d.recipes.classic_milk_tea.made, 4)
		T.eq(d.settings.music, 0.6)
	end)
	T.it("sanitizes corrupt numbers", function()
		local d = DataSchema.migrate({ version = 1, coins = -5, xp = 0 / 0, settings = { music = 7 } })
		T.eq(d.coins, 0); T.eq(d.xp, 0); T.eq(d.settings.music, 1)
	end)
	T.it("flags data from a newer version instead of downgrading it", function()
		T.truthy(DataSchema.migrate({ version = 999, coins = 10 }).__fromFuture)
	end)
	T.it("session locks", function()
		T.truthy(DataSchema.canAcquireLock(nil, "A", 100, 60))
		T.truthy(DataSchema.canAcquireLock({ jobId = "A", time = 99 }, "A", 100, 60))
		T.eq(DataSchema.canAcquireLock({ jobId = "B", time = 90 }, "A", 100, 60), false)
		T.truthy(DataSchema.canAcquireLock({ jobId = "B", time = 10 }, "A", 100, 60), "stale lock")
	end)
	T.it("trims receipts to newest N", function()
		local r = {}
		for i = 1, 10 do r["p" .. i] = i end
		DataSchema.trimReceipts(r, 3)
		local n = 0
		for _ in r do n += 1 end
		T.eq(n, 3); T.truthy(r.p10 and r.p9 and r.p8)
	end)
end)

T.describe("EconomyLogic", function()
	T.it("levels from xp", function()
		T.eq(EconomyLogic.levelForXp(Economy, 0), 1)
		T.eq(EconomyLogic.levelForXp(Economy, 59), 1)
		T.eq(EconomyLogic.levelForXp(Economy, 60), 2)
		T.eq(EconomyLogic.levelForXp(Economy, 10 ^ 9), #Economy.LevelXp + 1)
		local into, need = EconomyLogic.levelProgress(Economy, 70)
		T.eq(into, 10); T.eq(need, 120)
	end)
	T.it("rejected drinks pay nothing", function()
		local r = EconomyLogic.drinkReward(Economy, deps.Recipes.ById.classic_milk_tea, 0, false, {}, true)
		T.eq(r.coins, 0); T.eq(r.xp, 0)
	end)
	T.it("large cup bonus", function()
		local small = EconomyLogic.drinkReward(Economy, deps.Recipes.ById.matcha_latte, 2, false, {}, false)
		local big = EconomyLogic.drinkReward(Economy, deps.Recipes.ById.matcha_latte, 2, true, {}, false)
		T.truthy(big.coins > small.coins)
	end)
end)

T.describe("RateLimiter", function()
	T.it("allows bursts then throttles, then refills", function()
		local now = 0
		local rl = RateLimiter.new(3, 1, function() return now end)
		T.truthy(rl:allow("p")); T.truthy(rl:allow("p")); T.truthy(rl:allow("p"))
		T.eq(rl:allow("p"), false)
		T.truthy(rl:allow("q"), "per-key buckets")
		now = 1.5
		T.truthy(rl:allow("p"))
	end)
end)

T.describe("Config integrity", function()
	T.it("audio: every sound the game plays has a valid asset id, sane volume and play window", function()
		local Audio = require("src/shared/Config/Audio")
		local function check(name, d)
			assert(type(d.id) == "string" and string.match(d.id, "^rbxassetid://%d+$"), name .. ": bad id " .. tostring(d.id))
			assert(d.volume > 0 and d.volume <= 2, name .. ": volume out of range")
			assert(d.start == nil or d.start >= 0, name .. ": negative start")
			assert(d.length == nil or d.length > 0, name .. ": bad length")
		end
		local used = { "ui_click", "ui_open", "cup_place", "pour", "kettle_bubble", "pearls_drop", "ice_rattle", "shake",
			"seal_click", "straw_pop", "coins", "happy_customer", "recipe_discovered", "upgrade", "perfect", "gentle_oops" }
		for _, k in used do
			assert(Audio.Sfx[k], "missing sfx " .. k)
			check(k, Audio.Sfx[k])
		end
		assert(#Audio.Music >= 2, "playlist needs at least 2 tracks")
		local seen = {}
		for i, d in Audio.Music do
			check("music " .. i, d)
			assert(not seen[d.id], "duplicate track " .. d.id)
			seen[d.id] = true
		end
		check("birds_wind", Audio.Ambience.birds_wind)
	end)
	T.it("every recipe uses real ingredients of the right category, unlocked by its level", function()
		local I = deps.Ingredients
		for _, r in deps.Recipes.List do
			local function check(id, cat)
				local ing = I.ById[id]
				assert(ing, r.id .. ": missing ingredient " .. id)
				assert(ing.category == cat, r.id .. ": " .. id .. " is not " .. cat)
				assert(ing.unlockLevel <= r.unlockLevel, r.id .. ": " .. id .. " unlocks after the recipe")
			end
			if r.tea then check(r.tea, "tea") end
			for _, a in r.addins do check(a, "addin") end
			for _, t in r.toppings do check(t, "topping") end
			assert(#r.addins <= I.MaxAddins and #r.toppings <= I.MaxToppings, r.id .. " exceeds cup capacity")
		end
	end)
	T.it("no two recipes share an ingredient set (discovery must be unambiguous)", function()
		local seen = {}
		for _, r in deps.Recipes.List do
			local a = table.clone(r.addins); table.sort(a)
			local t = table.clone(r.toppings); table.sort(t)
			local key = (r.tea or "-") .. "|" .. table.concat(a, ",") .. "|" .. table.concat(t, ",")
			assert(not seen[key], r.id .. " duplicates " .. tostring(seen[key]))
			seen[key] = r.id
		end
	end)
	T.it("themes: valid hex colors for every role, one free default", function()
		local Themes = deps.Themes
		local free = 0
		for _, t in Themes.List do
			for _, role in { "wall", "floor", "trim", "roof", "awning" } do
				assert(string.match(t.colors[role], "^#%x%x%x%x%x%x$"), t.id .. "." .. role)
			end
			if t.colors.accent then assert(string.match(t.colors.accent, "^#%x%x%x%x%x%x$"), t.id .. ".accent") end
			if t.cost == 0 then free += 1 end
		end
		T.eq(free, 1); T.truthy(Themes.ById[Themes.Default])
	end)
	T.it("starter recipes are free and level 1", function()
		for _, id in deps.Recipes.StarterIds do
			local r = deps.Recipes.ById[id]
			T.eq(r.unlockLevel, 1); T.eq(r.unlockCost, 0)
		end
	end)
end)


T.describe("DevCommands (Studio test tools)", function()
	T.it("coins, level up to max, tutorial replay, wipe in place", function()
		local d = DataSchema.migrate(nil)
		T.eq(DevCommands.apply(Economy, d, "coins"), true); T.eq(d.coins, 1000)
		for _ = 1, #Economy.LevelXp do
			T.eq(DevCommands.apply(Economy, d, "levelUp"), true)
		end
		T.eq(EconomyLogic.levelForXp(Economy, d.xp), #Economy.LevelXp + 1)
		T.eq(DevCommands.apply(Economy, d, "levelUp"), false) -- already max
		d.stats.served = 9; d.tutorial.done = true
		DevCommands.apply(Economy, d, "replayTutorial")
		T.eq(d.tutorial.done, false); T.eq(d.stats.served, 0)
		d.__lock = { jobId = "x", time = 5 }
		local same = d
		DevCommands.apply(Economy, d, "reset")
		T.eq(same, d); T.eq(d.coins, 0); T.eq(d.xp, 0); T.eq(d.__lock.jobId, "x")
		T.eq(DevCommands.apply(Economy, d, "nope"), false)
	end)
end)

return T
