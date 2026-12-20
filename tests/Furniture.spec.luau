local T = require("tests/TestKit")
local FL = require("src/shared/Logic/FurnitureLogic")
local F = require("src/shared/Config/Furniture")
local L = require("src/shared/Config/CafeLayout")

local function P(id, x, z, r) return { id = id, x = x, z = z, r = r or 0 } end

T.describe("Furniture catalog", function()
	T.it("25–40 items, every category and all six themes used, sane prices/footprints", function()
		T.truthy(#F.List >= 25 and #F.List <= 40, "#items " .. #F.List)
		local cats, themes = {}, {}
		for _, c in F.Categories do cats[c.id] = 0 end
		for _, t in F.Themes do themes[t.id] = 0 end
		for _, it in F.List do
			T.truthy(cats[it.category], it.id .. " category"); cats[it.category] += 1
			T.truthy(themes[it.theme], it.id .. " theme"); themes[it.theme] += 1
			T.truthy(it.price > 0 and it.price <= 400, it.id .. " price")
			T.truthy(it.w >= 1 and it.d >= 1 and it.w <= 3 and it.d <= 3, it.id .. " footprint")
			T.truthy(#it.parts >= 1 and #it.parts <= 8, it.id .. " part count")
			if it.light then T.truthy(it.parts[it.light.part], it.id .. " light part") end
		end
		for id, n in cats do T.truthy(n >= 2, "category " .. id .. " has " .. n) end
		for id, n in themes do T.truthy(n >= 3, "theme " .. id .. " has " .. n) end
	end)
	T.it("every item fits somewhere in the default layout, in every rotation", function()
		for _, it in F.List do
			for r = 0, 3 do
				local found = false
				for _, zn in L.Zones do
					for x = zn.x0, zn.x1, 1 do
						for z = zn.z0, zn.z1, 1 do
							local sx, sz = FL.snap(F, it, r, x, z)
							if FL.canPlace(F, L, {}, P(it.id, sx, sz, r)) then found = true break end
						end
						if found then break end
					end
					if found then break end
				end
				T.truthy(found, it.id .. " r" .. r .. " has no legal spot")
			end
		end
	end)
end)

T.describe("FurnitureLogic", function()
	T.it("snaps edges to the 2-stud grid; rotation swaps the footprint", function()
		local bench = F.ById.bench_garden -- 2x1 cells = 4x2 studs
		local x, z = FL.snap(F, bench, 0, 10.3, 26.4)
		T.eq(x, 10); T.eq(z, 27)
		x, z = FL.snap(F, bench, 1, 10.3, 26.4)
		T.eq(x, 11); T.eq(z, 26)
		local w, d = FL.size(F, bench, 1)
		T.eq(w, 2); T.eq(d, 4)
	end)
	T.it("allows a clear yard spot; rejects paths, seats, doors, outside zones, overlaps", function()
		local ok = FL.canPlace(F, L, {}, P("potted_fern", 15, 27))
		T.truthy(ok, "clear yard corner")
		T.eq(select(2, FL.canPlace(F, L, {}, P("potted_fern", 1, 27))), "path") -- queue line
		T.eq(select(2, FL.canPlace(F, L, {}, P("potted_fern", 13, 17))), "blocked") -- seat
		T.eq(select(2, FL.canPlace(F, L, {}, P("potted_fern", -11, 13))), "blocked") -- side door
		T.eq(select(2, FL.canPlace(F, L, {}, P("potted_fern", 1, 1))), "zone") -- barista work area
		T.eq(select(2, FL.canPlace(F, L, {}, P("potted_fern", 1, 61))), "zone") -- someone else's street
		local placed = { P("potted_fern", 15, 27) }
		T.eq(select(2, FL.canPlace(F, L, placed, P("chair_oak", 15, 27))), "overlap")
		T.truthy(FL.canPlace(F, L, placed, P("potted_fern", 15, 27), 1), "moving an item onto its own spot")
		T.eq(select(2, FL.canPlace(F, L, {}, P("nope", 15, 27))), "unknown")
		T.eq(select(2, FL.canPlace(F, L, {}, P("potted_fern", 15.4, 27))), "bad") -- unsnapped
		T.eq(select(2, FL.canPlace(F, L, {}, P("potted_fern", 15, 27, 5))), "bad")
		T.eq(select(2, FL.canPlace(F, L, {}, P("potted_fern", 0 / 0, 27))), "bad")
	end)
	T.it("rugs go under furniture and on paths, but not on other rugs or outside zones", function()
		local placed = { P("table_round_oak", 14, 28) }
		T.truthy(FL.canPlace(F, L, placed, P("rug_strawberry", 14, 28)), "rug under a table")
		T.truthy(FL.canPlace(F, L, {}, P("rug_strawberry", 0, 28)), "rug across the queue path")
		table.insert(placed, P("rug_strawberry", 14, 28))
		T.eq(select(2, FL.canPlace(F, L, placed, P("rug_strawberry", 15, 27 + 1))), "bad")
		T.eq(select(2, FL.canPlace(F, L, placed, P("rug_strawberry", 16, 28))), "overlap")
	end)
	T.it("every customer walk line in the layout stays clear (seats are on a path end)", function()
		-- The seat positions in CafeLayout must match WorldService (±12±2.4, 17) and tier 2 (±18, 21±2.2).
		for _, s in { { -14.4, 17 }, { -9.6, 17 }, { 9.6, 17 }, { 14.4, 17 }, { -18, 18.8 }, { 18, 23.2 } } do
			local hit = false
			for _, seg in L.Paths do if seg[3] == s[1] and seg[4] == s[2] then hit = true end end
			T.truthy(hit, "path to seat " .. s[1] .. "," .. s[2])
		end
	end)
	T.it("storage counts and save sanitizing", function()
		T.eq(FL.inStorage({ chair_oak = 2 }, { P("chair_oak", 15, 27) }, "chair_oak"), 1)
		T.eq(FL.inStorage({}, {}, "chair_oak"), 0)
		local s = FL.sanitize(F, L, {
			owned = { chair_oak = 99, ghost = 3, potted_fern = 1, bonsai = 0 / 0 },
			placed = { P("chair_oak", 15, 27), P("chair_oak", 15, 27), P("potted_fern", 1, 27), P("ghost", 15, 29), "junk", P("chair_oak", 17, 27) },
		})
		T.eq(s.owned.chair_oak, F.MaxOwnedEach); T.eq(s.owned.ghost, nil); T.eq(s.owned.bonsai, nil)
		T.eq(#s.placed, 2) -- duplicate overlap, path, unknown and junk dropped
		T.eq(#FL.sanitize(F, L, "garbage").placed, 0)
	end)
	T.it("café names: length, allowed characters, whitespace", function()
		T.eq(FL.cleanName(F, "  Mochi   Moon  Café "), nil) -- é is not plain ASCII
		T.eq(FL.cleanName(F, "  Mochi   Moon  "), "Mochi Moon")
		T.eq(select(2, FL.cleanName(F, "ab")), "short")
		T.eq(select(2, FL.cleanName(F, string.rep("a", 21))), "long")
		T.eq(select(2, FL.cleanName(F, "<b>hi</b>")), "chars")
		T.eq(FL.cleanName(F, "Kev's Tea & Co."), "Kev's Tea & Co.")
		T.eq(select(2, FL.cleanName(F, 42)), "bad")
	end)
end)
