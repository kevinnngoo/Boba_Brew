--!strict
-- Builds a furniture Model from its Config/Furniture part list. Shared so the server's real
-- piece and the client's placement ghost are the same shape. Model pivot = floor centre.
local Furniture = require(script.Parent.Config.Furniture)
local Util = require(script.Parent.Util)

local FurnitureBuilder = {}

local MATERIALS: { [string]: Enum.Material } = {
	Wood = Enum.Material.Wood, WoodPlanks = Enum.Material.WoodPlanks, Fabric = Enum.Material.Fabric,
	Metal = Enum.Material.Metal, Slate = Enum.Material.Slate, Plaster = Enum.Material.Plaster,
	Glass = Enum.Material.Glass, Grass = Enum.Material.Grass, Marble = Enum.Material.Marble,
	SmoothPlastic = Enum.Material.SmoothPlastic,
}
FurnitureBuilder.Materials = MATERIALS

-- cf = where the item's floor centre goes (already rotated). accent = the shop's colour.
function FurnitureBuilder.build(id: string, cf: CFrame, accent: Color3?, ghost: boolean?): Model
	local item = Furniture.ById[id]
	assert(item, "unknown furniture " .. tostring(id))
	local model = Instance.new("Model")
	model.Name = "F_" .. id
	model:SetAttribute("FurnitureId", id)
	local solid = item.layer ~= "rug" and not ghost
	local base: BasePart? = nil
	for i, d in item.parts do
		local shape, sx, sy, sz, px, py, pz, color, mat = d[1], d[2], d[3], d[4], d[5], d[6], d[7], d[8], d[9]
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = solid
		p.CanTouch = false
		p.CanQuery = not ghost -- the client taps real pieces to edit them
		p.CastShadow = not ghost and item.layer ~= "rug"
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Material = MATERIALS[mat or "SmoothPlastic"] or Enum.Material.SmoothPlastic
		p.Color = if color == "accent" then (accent or Util.color("#F4B8C8")) else Util.color(color)
		local local_ = CFrame.new(px, py, pz)
		if shape == "c" then
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(sy, sx, sz) -- cylinders run along X: stand it up
			local_ = local_ * CFrame.Angles(0, 0, math.pi / 2)
		elseif shape == "s" then
			p.Shape = Enum.PartType.Ball
			p.Size = Vector3.new(sx, sx, sx)
		else
			p.Size = Vector3.new(sx, sy, sz)
		end
		p.CFrame = cf * local_
		if ghost then
			p.Transparency = 0.45
			p.Material = Enum.Material.SmoothPlastic
		elseif p.Material == Enum.Material.Glass then
			p.Transparency = 0.35
		end
		p.Name = "P" .. i
		p.Parent = model
		if i == 1 then
			base = p
		end
		if item.light and item.light.part == i and not ghost then
			local l = Instance.new("PointLight")
			l.Range = item.light.range
			l.Brightness = item.light.brightness
			l.Color = Color3.fromRGB(255, 214, 170)
			l.Shadows = false
			l:SetAttribute("Lamp", item.light.brightness)
			l.Parent = p
			p.Material = Enum.Material.SmoothPlastic
		end
	end
	model.PrimaryPart = base
	return model
end

-- Plot-local placement → world CFrame (origin = the shop's origin CFrame, y = floor height).
function FurnitureBuilder.placeCF(origin: CFrame, x: number, y: number, z: number, r: number): CFrame
	return origin * CFrame.new(x, y, z) * CFrame.Angles(0, -r * math.pi / 2, 0)
end

return FurnitureBuilder
