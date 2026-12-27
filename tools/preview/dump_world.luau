-- Headless smoke run: executes Roblox-facing modules against RobloxMock.
-- Run from repo root: tools/luau-runner/target/release/luau-runner tests/smoke/run_smoke.luau
local Mock = require("tests/smoke/RobloxMock")
-- `require("src/shared")` path-proxy stands in for ReplicatedStorage.Shared
local sharedProxy = setmetatable({ __path = "src/shared" }, {
	__index = function(_, k)
		local function px(path)
			return setmetatable({ __path = path }, { __index = function(_, kk) return px(path .. "/" .. kk) end })
		end
		return px("src/shared/" .. k)
	end,
})
Mock.install(sharedProxy)
-- Builds the real world with WorldService/CustomerService on the Roblox mock and prints every
-- visible part (and SurfaceGui text) as JSON for tools/preview/render.html.
-- Usage: luau-runner tools/preview/dump_world.luau > world.json
local WorldService = require("src/server/Services/WorldService")
local CustomerService = require("src/server/Services/CustomerService")
local Customers = require("src/shared/Config/Customers")
local CupBuilder = require("src/shared/CupBuilder")
local realPrint = print
print = function() end
WorldService.Init()
local plots = WorldService.all()
-- Shop 1: upgraded (Tier 2, strawberry theme, lights + flowers). Shop 2: classic starter. Others: a mix.
WorldService.applyCosmetics(plots[1], { fairy_lights = true, flower_boxes = true }, 2, "strawberry_cafe")
WorldService.applyCosmetics(plots[3], { fairy_lights = true }, 1, "matcha_garden")
WorldService.applyCosmetics(plots[4], {}, 1, "taro_dream", { floor = "theme", wall = "theme", accent = "sunny", roof = "slate" }) -- 0.7.1 outside paint
WorldService.applyCosmetics(plots[5], { flower_boxes = true }, 2, "ocean_breeze")
local p1 = plots[1]
-- Shop 1 is owned by a sample player, with a few learned recipes on its menu board.
local owner = Instance.new("Player")
Mock.setInternal(owner, "UserId", 101)
Mock.setInternal(owner, "DisplayName", "Mochi")
local claimed = WorldService.claim(owner)
if claimed then
	WorldService.setMenu(claimed, { "Classic Milk Tea", "Strawberry Milk Tea", "Brown Sugar Pearl Milk", "Matcha Latte" })
end
-- 0.6.0 decorating sample: shop 1 has a furnished yard + window corner, oak floor, a café name.
-- Every piece goes through the real FurnitureLogic rules (the dump fails on an illegal spot).
do
	local Furniture = require("src/shared/Config/Furniture")
	local CafeLayout = require("src/shared/Config/CafeLayout")
	local FurnitureLogic = require("src/shared/Logic/FurnitureLogic")
	local want = {
		{ "rug_taro_cloud", -14, 27, 0 }, { "table_low_taro", -14, 28, 0 }, { "cushion_sakura", -17, 27, 0 }, { "cushion_sakura", -11, 27, 0 },
		{ "paper_lantern", -19, 27, 0 }, { "sakura_sapling", -19, 29, 0 },
		{ "rug_matcha", 15, 28, 0 }, { "picnic_table", 15, 28, 0 }, { "potted_fern", 19, 29, 0 }, { "garden_lantern", 11, 29, 0 },
		{ "sign_chalk", 5, 13, 0 }, { "fruit_crate", 7, 13, 0 },
		{ "bookshelf_taro", -14, -2, 1 }, { "chair_strawberry", -11, -1, 0 }, { "floor_lamp_taro", -11, -3, 0 }, { "cat_bed", -13, 1, 0 },
	}
	local placed = {}
	for _, w in want do
		local q = { id = w[1], x = w[2], z = w[3], r = w[4] }
		q.x, q.z = FurnitureLogic.snap(Furniture, Furniture.ById[q.id], q.r, q.x, q.z) -- like the client
		local ok, why = FurnitureLogic.canPlace(Furniture, CafeLayout, placed, q)
		assert(ok, "sample furniture " .. w[1] .. " is not allowed there: " .. tostring(why))
		table.insert(placed, q)
	end
	WorldService.buildFurniture(p1, placed, 2)
	WorldService.applyCosmetics(p1, { fairy_lights = true, flower_boxes = true }, 2, "strawberry_cafe", { floor = "oak", wall = "theme" })
	p1.sign.Text = "Mochi Moon"
end
-- Customers: one ordering at the counter, one waiting behind, two seated.
local defs = Customers.List or Customers
local function npc(i, cf, order)
	local n = CustomerService._buildNpc(defs[i], cf)
	if order then CustomerService._fillBubble(n, order) end
	return n
end
npc(1, p1.queueCF, { recipeId = "strawberry_milk_tea", cup = "cup_large", ice = "less", sweet = "half" })
npc(2, p1.queueCF * CFrame.new(0, 0, 4.5))
npc(3, p1.seatCFs[1])
npc(4, p1.seatCFs[2])
npc(5, plots[2].queueCF, { recipeId = "classic_milk_tea", cup = "cup_regular", ice = "regular", sweet = "half" })
-- 0.7.0: shop 7 is a tier-3 Boba Café with all three staff on shift and a guest at the pickup window.
do
	local p5 = plots[7]
	WorldService.applyCosmetics(p5, { flower_boxes = true, fairy_lights = true }, 3, "ocean_breeze")
	local Employees = require("src/shared/Config/Employees")
	local EmployeeService = require("src/server/Services/EmployeeService")
	for _, e in Employees.List do
		EmployeeService._buildStaff(e, p5.staffPosts[e.post], workspace)
	end
	npc(6, p5.queueCF, { recipeId = "matcha_latte", cup = "cup_regular", ice = "regular", sweet = "half" })
	npc(7, p5.queueCF * CFrame.new(0, 0, 4.5))
	npc(12, p5.queueCF * CFrame.new(0, 0, 9)) -- the rare VIP, Duchess Dot
	npc(10, p5.seatCFs[1])
	npc(11, p5.seatCFs[2])
	npc(2, p5.pickupCF, { recipeId = "classic_milk_tea", cup = "cup_regular", ice = "regular", sweet = "regular" })
end
-- 0.7.0 plaza boards with sample text (in game: PlazaService / each player's client fill them in).
do
	local PlazaService = require("src/server/Services/PlazaService")
	WorldService.leaderboardRows.Text = PlazaService.rows({ { name = "Mochi", served = 142, cozy = 52, cozyName = "🌷 Charming" }, { name = "Kiwi", served = 97, cozy = 74, cozyName = "☁️ Dreamy" }, { name = "Bun", served = 63, cozy = 30, cozyName = "🧸 Snug" }, { name = "Pip", served = 21 } })
	for _, d in workspace:GetDescendants() do
		if d.Name == "Body" and d.Parent and d.Parent.Name == "Specials" then
			d.Text = "⭐ Today's Special\nMatcha Latte\n+coins & XP at your café today!"
		end
	end
	npc(9, CFrame.new(-56, 0, 29) * CFrame.Angles(0, math.pi, 0)) -- relaxing by an outdoor table
end
-- Cups are built around the origin; move every part (the mock's Model:PivotTo doesn't move children).
local function placeModel(m, at)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CFrame = at * d.CFrame
		end
	end
end
-- A finished drink on shop 1's counter.
local okCup, cup = pcall(CupBuilder.build, { cup = "cup_large", tea = "black_tea", addins = { "strawberry", "milk" }, toppings = { "strawberry_pearls" }, sealed = true })
if okCup and cup then
	local counter = p1.stations.Counter
	local at = (counter:IsA("Model") and counter:GetPivot() or counter.CFrame) * CFrame.new(1.5, 2.2, 0)
	if cup:IsA("Model") then placeModel(cup, at) end
	cup.Parent = workspace
end
-- 0.7.2 cup designs: three finished drinks wearing sleeves, next to it.
do
	local Cups = require("src/shared/Config/Cups")
	local counter = p1.stations.Counter
	local base = (counter:IsA("Model") and counter:GetPivot() or counter.CFrame)
	for i, id in { "strawberry_dots", "matcha_stripes", "taro_stars", "sunny_hearts" } do
		local okC, c = pcall(CupBuilder.build, { cup = "cup_regular", tea = "black_tea", addins = { "milk" }, toppings = { "tapioca" }, shaken = true, sealed = true }, { design = Cups.ById[id] })
		if okC and c then
			placeModel(c, base * CFrame.new(-1.5 - i * 3, 0.4, 0))
			c.Parent = workspace
		end
	end
end
print = realPrint

local out = {}
local function en(v, default)
	return if type(v) == "table" and type(v.Name) == "string" then v.Name else default
end
local function n(x) return string.format("%.3f", x) end
local function col(c, dflt)
	if type(c) ~= "table" or type(c.R) ~= "number" then return dflt end
	return string.format('"#%02x%02x%02x"', math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)) end
local function esc(s) return (string.gsub(s, '[%c"\\]', function(ch) return string.format("\\u%04x", string.byte(ch)) end)) end
local function hidden(inst)
	-- parts parked outside the world (e.g. hidden cosmetics) are not in workspace
	local a = inst
	while a do
		if a == workspace then return false end
		a = a.Parent
	end
	return true
end
for _, d in workspace:GetDescendants() do
	if d:IsA("BasePart") and not hidden(d) and (tonumber(d.Transparency) or 0) < 0.98 then
		local cf = d.CFrame
		local r = cf.r
		local shape = if d.ClassName == "Part" then en(d.Shape, "Block") else d.ClassName
		local texts = {}
		for _, g in d:GetChildren() do
			if g.ClassName == "SurfaceGui" then
				for _, t in g:GetDescendants() do
					if t.ClassName == "TextLabel" and t.Text ~= "" then
						table.insert(texts, string.format('{"face":"%s","text":"%s","color":%s,"bg":%s,"bgT":%s}', en(g.Face, "Front"), esc(t.Text), col(t.TextColor3, '"#000000"'), col(t.BackgroundColor3, '"#ffffff"'), n(tonumber(t.BackgroundTransparency) or 0)))
					end
				end
			end
		end
		local light = d:FindFirstChildOfClass("PointLight")
		table.insert(out, string.format('{"s":"%s","sz":[%s,%s,%s],"p":[%s,%s,%s],"r":[%s],"c":%s,"t":%s,"m":"%s","tx":[%s]%s}',
			shape, n(d.Size.X), n(d.Size.Y), n(d.Size.Z), n(cf.p.X), n(cf.p.Y), n(cf.p.Z),
			table.concat({ n(r[1]), n(r[2]), n(r[3]), n(r[4]), n(r[5]), n(r[6]), n(r[7]), n(r[8]), n(r[9]) }, ","),
			col(d.Color, '"#a3a2a5"'), n(tonumber(d.Transparency) or 0), en(d.Material, "Plastic"), table.concat(texts, ","),
			if light then string.format(',"light":%s', col(light.Color, '"#ffffff"')) else ""))
	end
end
local shops = {}
for _, p in plots do
	local o = p.origin
	table.insert(shops, string.format('{"id":%d,"p":[%s,%s,%s],"look":[%s,%s,%s]}', p.id, n(o.p.X), n(o.p.Y), n(o.p.Z), n(o.LookVector.X), n(o.LookVector.Y), n(o.LookVector.Z)))
end
realPrint('{"parts":[' .. table.concat(out, ",\n") .. '],"shops":[' .. table.concat(shops, ",") .. "]}")
