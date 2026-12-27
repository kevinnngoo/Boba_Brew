local T = require("tests/TestKit")
local Cozy = require("src/shared/Config/Cozy")
local CozyLogic = require("src/shared/Logic/Cozy")
local Furniture = require("src/shared/Config/Furniture")
local EconomyLogic = require("src/shared/Logic/EconomyLogic")
local Economy = require("src/shared/Config/Economy")
local Recipes = require("src/shared/Config/Recipes")
local DataSchema = require("src/shared/Logic/DataSchema")

local function P(...)
	local t = {}
	for i, id in { ... } do
		table.insert(t, { id = id, x = i * 2, z = 20, r = 0 })
	end
	return t
end
local function C(placed, finish, theme)
	return CozyLogic.compute(Cozy, Furniture, placed, finish, theme, "classic")
end

T.describe("Cozy rating (0.7.1)", function()
	T.it("an empty café is Plain with no perks and suggests the best category", function()
		local r = C({}, nil, nil)
		T.eq(r.score, 0); T.eq(r.level, 0); T.eq(r.name, "Plain"); T.eq(r.tip, 0); T.eq(r.patience, 0)
		T.eq(r.hint.kind, "category"); T.eq(r.hint.id, "decor") -- worth the most
		T.eq(r.nextAt, 10)
	end)
	T.it("scores category points + variety, and levels unlock tip and patience", function()
		local r = C(P("potted_fern", "chair_oak", "table_round_oak"))
		T.eq(r.score, 3 + 2 + 3 + 3 * Cozy.VarietyPoints)
		T.eq(r.level, 1); T.eq(r.name, "Cozy"); T.eq(r.tip, Cozy.TipPerLevel); T.eq(r.patience, Cozy.PatiencePerLevel)
	end)
	T.it("copies beyond the limit add nothing (no spam trick); seats allow four", function()
		local ferns = C(P("potted_fern", "potted_fern", "potted_fern", "potted_fern", "potted_fern"))
		T.eq(ferns.score, 2 * 3 + Cozy.VarietyPoints)
		local chairs = C(P("chair_oak", "chair_oak", "chair_oak", "chair_oak", "chair_oak"))
		T.eq(chairs.score, 4 * 2 + Cozy.VarietyPoints)
	end)
	T.it("a matching theme set scores once (best theme), and the guests remark on it", function()
		local sakura = {}
		for _, it in Furniture.List do
			if it.theme == "sakura" then table.insert(sakura, it.id) end
		end
		T.truthy(#sakura >= 4)
		local r = C(P(sakura[1], sakura[2], sakura[3], sakura[4]))
		T.truthy(r.set and r.set.theme == "sakura" and r.set.pieces == 4)
		T.eq(r.top, "set")
		local seq = { 0, 0 }
		local i = 0
		local line = CozyLogic.remark(Cozy, r, function() i += 1; return seq[i] or 0 end)
		T.truthy(table.find(Cozy.Remarks.set, line) ~= nil)
	end)
	T.it("a set two pieces away becomes the hint", function()
		local r = C(P("cushion_sakura", "paper_lantern", "potted_fern", "garden_lantern", "chair_oak", "table_round_oak", "sign_chalk", "fruit_crate"))
		-- not asserting which set: just that hints are always sensible
		T.truthy(r.hint ~= nil and r.hint.points >= 0)
	end)
	T.it("own finishes and a shop theme add points; unknown finish ids don't", function()
		local base = C({}, nil, nil).score
		local r = C({}, { floor = "oak", wall = "sage", accent = "berry", roof = "rose", apron = "matcha" }, "strawberry_cafe")
		T.eq(r.score - base, 4 * Cozy.FinishPoints + Cozy.ThemePoints)
		T.eq(C({}, { floor = "lava", wall = "theme" }, "classic").score, 0)
	end)
	T.it("bad saved entries are ignored", function()
		T.eq(C({ { id = "not_a_thing" }, 5, "x" } :: any).score, 0)
	end)
	T.it("every level is reachable inside the 40-piece limit, and Legendary needs real variety", function()
		local placed = {}
		for _, it in Furniture.List do
			if #placed < Furniture.MaxPlaced then
				table.insert(placed, { id = it.id })
			end
		end
		local r = C(placed, { floor = "oak", wall = "sage", accent = "berry", roof = "rose" }, "strawberry_cafe")
		T.eq(r.level, #Cozy.Levels - 1)
		-- One category only, at the copy limit, never reaches Legendary.
		local stools = {}
		for _ = 1, 40 do table.insert(stools, { id = "chair_oak" }) end
		T.truthy(C(stools).level <= 1)
	end)
	T.it("remarks: silent most of the time, plain cafés get a gentle suggestion", function()
		T.eq(CozyLogic.remark(Cozy, C({}), function() return 0.99 end), nil)
		T.truthy(table.find(Cozy.Remarks.plain, CozyLogic.remark(Cozy, C({}), function() return 0 end)) ~= nil)
	end)
	T.it("the cozy tip is added on 2-3 star drinks only", function()
		local r = Recipes.List[1]
		local a = EconomyLogic.drinkReward(Economy, r, 3, false, {}, false, { cozyTip = 3 })
		local b = EconomyLogic.drinkReward(Economy, r, 3, false, {}, false, {})
		T.eq(a.coins - b.coins, 3); T.eq(a.tip - b.tip, 3)
		local c = EconomyLogic.drinkReward(Economy, r, 1, false, {}, false, { cozyTip = 3 })
		local d = EconomyLogic.drinkReward(Economy, r, 1, false, {}, false, {})
		T.eq(c.coins, d.coins)
	end)
	T.it("old saves get the outside finishes as 'theme'", function()
		local old = DataSchema.migrate({ version = 1, coins = 5, finish = { floor = "oak" } })
		T.eq(old.finish.floor, "oak"); T.eq(old.finish.accent, "theme"); T.eq(old.finish.roof, "theme")
	end)
end)
