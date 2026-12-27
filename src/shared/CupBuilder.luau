--!strict
-- Builds a stylized boba cup Model from a drink snapshot (see DrinkLogic.snapshot).
-- Used by the client preview (animated) and by the server for the cup a barista holds / a
-- customer carries. Each visual element gets attributes Kind + Key so animators can find
-- "what is new" between two snapshots.

local Config = script.Parent.Config
local Ingredients = require(Config.Ingredients)
local Recipes = require(Config.Recipes)
local Palette = require(Config.Palette)
local Util = require(script.Parent.Util)

local CupBuilder = {}

local RADIUS = 1.35
local CUP_H = { cup_regular = 4, cup_large = 4.8 }
local ICE_COUNT = { none = 0, less = 2, regular = 4, extra = 6 }
local GOLDEN = math.pi * (3 - math.sqrt(5))

CupBuilder.Radius = RADIUS

local function part(model: Model, kind: string, key: string, props: { [string]: any }): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		(p :: any)[k] = v
	end
	p:SetAttribute("Kind", kind)
	p:SetAttribute("Key", key)
	p.Parent = model
	return p
end

local function cyl(model: Model, kind: string, key: string, h: number, d: number, y: number, color: Color3, transparency: number?): BasePart
	return part(model, kind, key, {
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(h, d, d),
		CFrame = CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Color = color,
		Transparency = transparency or 0,
	})
end

-- Mixed color of everything liquid in the cup (used once shaken).
function CupBuilder.blendColor(snapshot: any): Color3?
	local base: Color3? = nil
	if snapshot.tea then
		base = Util.color(Ingredients.ById[snapshot.tea].color)
	end
	for _, id in snapshot.addins do
		local ing = Ingredients.ById[id]
		local c = Util.color(ing.color)
		if base == nil then
			base = c
		elseif ing.style == "streak" then
			base = (base :: Color3):Lerp(c, 0.2)
		elseif ing.style == "milk" then
			base = (base :: Color3):Lerp(c, 0.5)
		else
			base = (base :: Color3):Lerp(c, 0.45)
		end
	end
	return base
end

-- Unshaken layer order, bottom to top: fruit/flavors, tea, milk.
local function layerList(snapshot: any): { { key: string, color: Color3 } }
	local layers = {}
	for _, id in snapshot.addins do
		local ing = Ingredients.ById[id]
		if ing.style ~= "milk" and ing.style ~= "streak" then
			table.insert(layers, { key = id, color = Util.color(ing.color) })
		end
	end
	if snapshot.tea then
		table.insert(layers, { key = snapshot.tea, color = Util.color(Ingredients.ById[snapshot.tea].color) })
	end
	for _, id in snapshot.addins do
		local ing = Ingredients.ById[id]
		if ing.style == "milk" then
			table.insert(layers, { key = id, color = Util.color(ing.color) })
		end
	end
	if #layers == 0 and #snapshot.addins > 0 then
		-- streak-only drink: show the syrup as a thin base
		local ing = Ingredients.ById[snapshot.addins[1]]
		table.insert(layers, { key = ing.id, color = Util.color(ing.color) })
	end
	return layers
end

function CupBuilder.lidColor(snapshot: any, recipeId: string?): Color3
	local r = recipeId and Recipes.ById[recipeId]
	return Util.color(if r then r.lid else Palette.Cream)
end

-- opts: { recipeId: string? (for lid tint), anchored: boolean? (default true) }
-- 0.7.2 cup design sleeve: a band around the middle of the cup plus a few pattern parts (≤ 9 parts).
function CupBuilder.sleeve(model: Model, design: any, H: number)
	if not design or not design.sleeve then
		return
	end
	local h = H * 0.34
	local y = H * 0.46
	local d = RADIUS * 2 + 0.08
	local band = cyl(model, "sleeve", design.id, h, d, y, Util.color(design.sleeve), 0)
	band.Name = "Sleeve"
	band.Material = Enum.Material.SmoothPlastic
	local accent = Util.color(design.accent or "#FFFFFF")
	local pat = design.pattern
	if pat == "band" or pat == "stripes" then
		local rings = if pat == "band" then { 0 } else { -h * 0.3, h * 0.3 }
		for i, dy in rings do
			cyl(model, "sleeve", design.id .. "_ring" .. i, if pat == "band" then h * 0.22 else h * 0.14, d + 0.03, y + dy, accent, 0)
		end
	else
		local count = if pat == "hearts" then 4 else 6
		local r = d / 2 + 0.02
		for k = 1, count do
			local a = k * (math.pi * 2 / count)
			local dy = if k % 2 == 0 then h * 0.18 else -h * 0.18
			local cf = CFrame.new(math.cos(a) * r, y + dy, math.sin(a) * r) * CFrame.Angles(0, -a, 0)
			if pat == "stars" then
				part(model, "sleeve", design.id .. "_p" .. k, { Size = Vector3.new(0.08, 0.28, 0.28), CFrame = cf * CFrame.Angles(math.rad(45), 0, 0), Color = accent })
			elseif pat == "hearts" then
				part(model, "sleeve", design.id .. "_p" .. k, { Shape = Enum.PartType.Ball, Size = Vector3.new(0.3, 0.3, 0.3), CFrame = cf, Color = accent })
			else
				part(model, "sleeve", design.id .. "_p" .. k, { Shape = Enum.PartType.Ball, Size = Vector3.new(0.22, 0.22, 0.22), CFrame = cf, Color = accent })
			end
		end
	end
end

function CupBuilder.build(snapshot: any, opts: { recipeId: string?, anchored: boolean?, design: any? }?): Model
	local o = opts or {}
	local model = Instance.new("Model")
	model.Name = "BobaCup"
	local cupId = snapshot.cup or "cup_regular"
	local H = CUP_H[cupId] or 4
	local inner = RADIUS * 2 - 0.18

	local base = cyl(model, "cup", "base", 0.14, RADIUS * 2, 0.07, Util.color(Palette.CreamLight), 0.1)
	base.Name = "Base"
	model.PrimaryPart = base
	local shell = cyl(model, "cup", "shell", H, RADIUS * 2, H / 2, Color3.new(1, 1, 1), 0.72)
	shell.Name = "Shell"
	cyl(model, "cup", "rim", 0.16, RADIUS * 2 + 0.06, H - 0.08, Util.color(Palette.CreamLight), 0.15)

	local fillBottom, fillTop = 0.15, H * 0.82
	local hasLiquid = snapshot.tea ~= nil or #snapshot.addins > 0
	if hasLiquid then
		if snapshot.shaken then
			local c = CupBuilder.blendColor(snapshot) :: Color3
			local p = cyl(model, "layer", "mixed", fillTop - fillBottom, inner, (fillBottom + fillTop) / 2, c, 0.08)
			p:SetAttribute("Bottom", fillBottom)
		else
			local layers = layerList(snapshot)
			local each = (fillTop - fillBottom) / math.max(#layers, 1)
			for i, L in layers do
				local y0 = fillBottom + (i - 1) * each
				local p = cyl(model, "layer", L.key, each, inner, y0 + each / 2, L.color, 0.08)
				p:SetAttribute("Bottom", y0)
			end
		end
		-- syrup streaks ("tiger stripes") on the inner wall
		for _, id in snapshot.addins do
			local ing = Ingredients.ById[id]
			if ing.style == "streak" then
				for k = 1, 7 do
					local a = k * (math.pi * 2 / 7)
					part(model, "streak", id, {
						Size = Vector3.new(0.1, 1.5, 0.35),
						CFrame = CFrame.new(math.cos(a) * (RADIUS - 0.12), fillBottom + 0.8 + (k % 3) * 0.6, math.sin(a) * (RADIUS - 0.12))
							* CFrame.Angles(0, -a, math.rad(25)),
						Color = Util.color(ing.color),
						Transparency = 0.15,
					})
				end
			end
		end
	end

	-- Fruit pieces: small diced chunks suspended in the drink (one colour per fruit).
	if hasLiquid then
		local f = 0
		for _, id in snapshot.addins do
			local ing = Ingredients.ById[id]
			if ing.chunks then
				local c = Util.color(ing.color)
				for k = 1, 5 do
					f += 1
					local a = f * GOLDEN + 0.7
					local r = 0.35 + (k % 3) * 0.28
					local y = fillBottom + 0.9 + ((f * 0.37) % 1) * (fillTop - fillBottom - 1.4)
					part(model, "fruit", id, {
						Size = Vector3.new(0.3, 0.26, 0.3),
						CFrame = CFrame.new(math.cos(a) * r, y, math.sin(a) * r) * CFrame.Angles(a, a * 0.7, a * 0.3),
						Color = c:Lerp(Color3.new(1, 1, 1), 0.15),
					})
				end
			end
		end
	end

	-- Toppings: beads and jellies settle at the bottom; foam floats on top.
	local n = 0
	for ti, id in snapshot.toppings do
		local ing = Ingredients.ById[id]
		if ing.style == "foam" then
			local foamY = (if hasLiquid then fillTop else fillBottom) + 0.25
			cyl(model, "foam", id, 0.5, inner, foamY, Util.color(ing.color), 0)
		else
			local count = if ing.style == "bead" then 12 else 6
			for k = 1, count do
				n += 1
				local r = math.sqrt(k / count) * (RADIUS - 0.4)
				local a = n * GOLDEN
				local y = fillBottom + 0.22 + (ti - 1) * 0.32 + (k % 3) * 0.1
				local pos = CFrame.new(math.cos(a) * r, y, math.sin(a) * r)
				if ing.style == "bead" then
					part(model, "bead", id, { Shape = Enum.PartType.Ball, Size = Vector3.new(0.36, 0.36, 0.36), CFrame = pos, Color = Util.color(ing.color) })
				else
					part(model, "bead", id, {
						Size = Vector3.new(0.38, 0.38, 0.38),
						CFrame = pos * CFrame.Angles(a, a * 0.5, 0),
						Color = Util.color(ing.color),
						Transparency = 0.2,
						Material = Enum.Material.Glass,
					})
				end
			end
		end
	end

	-- Ice cubes float in the upper half.
	local ice = ICE_COUNT[snapshot.ice or "none"] or 0
	if hasLiquid then
		for k = 1, ice do
			local a = k * 2.1
			part(model, "ice", tostring(k), {
				Size = Vector3.new(0.55, 0.55, 0.55),
				CFrame = CFrame.new(math.cos(a) * 0.65, fillTop - 0.45 - (k % 2) * 0.5, math.sin(a) * 0.65) * CFrame.Angles(a, a * 1.3, 0.4),
				Color = Color3.fromRGB(235, 248, 255),
				Transparency = 0.35,
				Material = Enum.Material.Glass,
			})
		end
	end

	if snapshot.sealed then
		cyl(model, "lid", "lid", 0.08, RADIUS * 2 + 0.04, H + 0.03, CupBuilder.lidColor(snapshot, o.recipeId), 0.1)
		local straw = part(model, "straw", "straw", {
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(H * 0.95, 0.3, 0.3),
			CFrame = CFrame.new(0.35, H * 0.78, 0) * CFrame.Angles(0, 0, math.pi / 2 - math.rad(10)),
			Color = Util.color(Palette.Strawberry),
		})
		straw.Name = "Straw"
	end

	if snapshot.cup then
		CupBuilder.sleeve(model, o.design, H)
	end

	if o.anchored == false then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = false
				d.Massless = true
				if d ~= base then
					local w = Instance.new("WeldConstraint")
					w.Part0 = base
					w.Part1 = d
					w.Parent = d
				end
			end
		end
	end
	return model
end

-- Ingredient ids present in a snapshot (for diffing "what's new").
function CupBuilder.keys(snapshot: any): { [string]: boolean }
	local set = {}
	if snapshot.cup then set.cup = true end
	if snapshot.tea then set[snapshot.tea] = true end
	for _, id in snapshot.addins do set[id] = true end
	for _, id in snapshot.toppings do set[id] = true end
	if snapshot.ice then set["ice:" .. snapshot.ice] = true end
	if snapshot.shaken then set.shaken = true end
	if snapshot.sealed then set.sealed = true end
	return set
end

return CupBuilder
