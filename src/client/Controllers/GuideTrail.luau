--!strict
-- World guidance for the first drink (Figma "P2 · First order"):
--   * a soft glowing ring around the next station (always, alongside the ▼ marker), and
--   * a dotted trail on the floor from the player to that station (first drink only).
-- Client-only decoration: local parts, never collide, never block clicks or the camera.
local Players = game:GetService("Players")

local Theme = require(script.Parent.Theme)

local GuideTrail = {}

local MAX_DOTS = 18
local SPACING = 2.4 -- studs between dots
local STOP_SHORT = 3.5 -- the trail ends this far from the station
local HIDE_WITHIN = 7 -- close enough to use the prompt: no trail needed

local folder: Folder
local ring: Part
local anchor: Part
local dots: { Part } = {}
local target: BasePart? = nil
local trailOn = false
local phase = 0

local function decor(name: string, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Cylinder
	p.Size = size
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = Theme.C("Gold")
	p.Transparency = 1
	p.Parent = folder
	return p
end

-- Cylinders run along X; this turns one into a flat disc lying on the ground.
local FLAT = CFrame.Angles(0, 0, math.pi / 2)

-- World-space half extents of a part. Station parts can be rotated (Roblox cylinders lie
-- along X, so an upright kettle is turned 90°): Size.Y is NOT its height. Playtest bug: the
-- ▼ marker used a part-relative offset and floated beside the kettle instead of above it.
local function halfExtents(part: BasePart): Vector3
	local cf = part.CFrame
	local sx, sy, sz = part.Size.X / 2, part.Size.Y / 2, part.Size.Z / 2
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	return Vector3.new(
		math.abs(r.X) * sx + math.abs(u.X) * sy + math.abs(l.X) * sz,
		math.abs(r.Y) * sx + math.abs(u.Y) * sy + math.abs(l.Y) * sz,
		math.abs(r.Z) * sx + math.abs(u.Z) * sy + math.abs(l.Z) * sz
	)
end
GuideTrail._halfExtents = halfExtents

-- Top of the shop floor the station stands on (falls back to the station's own base).
local function floorY(part: BasePart): number
	local plot: Instance? = part.Parent
	while plot and not (plot:IsA("Model") and plot:GetAttribute("PlotId") ~= nil) do
		plot = plot.Parent
	end
	local floor = plot and plot:FindFirstChild("Floor", true) :: BasePart?
	if floor then
		return floor.Position.Y + floor.Size.Y / 2
	end
	return part.Position.Y - part.Size.Y / 2
end
GuideTrail._floorY = floorY

local function hideDots(from: number)
	for i = from, #dots do
		dots[i].Transparency = 1
	end
end

-- Recompute the trail; called a few times a second. Returns how many dots are showing.
function GuideTrail.step(dt: number): number
	phase += dt
	if not target then
		ring.Transparency = 1
		hideDots(1)
		return 0
	end
	local t = target
	local he = halfExtents(t)
	-- Ring: a breathing halo at the base of the station.
	local d = 2 * math.max(he.X, he.Z) + 2.2
	ring.Size = Vector3.new(0.12, d, d)
	ring.CFrame = CFrame.new(t.Position.X, t.Position.Y - he.Y + 0.06, t.Position.Z) * FLAT
	ring.Transparency = 0.45 + 0.2 * math.sin(phase * 4)

	local char = Players.LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not trailOn or not hrp then
		hideDots(1)
		return 0
	end
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local feetY = hrp.Position.Y - hrp.Size.Y / 2 - (if hum then hum.HipHeight else 2)
	local groundY = floorY(t)
	local from = Vector3.new(hrp.Position.X, 0, hrp.Position.Z)
	local to = Vector3.new(t.Position.X, 0, t.Position.Z)
	local flat = to - from
	local dist = flat.Magnitude
	if dist < HIDE_WITHIN then
		hideDots(1)
		return 0
	end
	local dir = flat.Unit
	local count = math.min(MAX_DOTS, math.floor((dist - STOP_SHORT - 1.5) / SPACING))
	for i = 1, count do
		local along = 1.5 + (i - 1) * SPACING
		local k = along / dist
		local y = feetY + (groundY - feetY) * k + 0.08
		local p = from + dir * along
		local dot = dots[i]
		dot.CFrame = CFrame.new(p.X, y, p.Z) * FLAT
		-- A wave runs along the trail toward the station.
		local w = 0.5 + 0.5 * math.sin(phase * 5 - i * 0.7)
		dot.Transparency = 0.15 + 0.45 * (1 - w)
	end
	hideDots(count + 1)
	return count
end

-- part: the next station (or nil). showTrail: draw the floor trail too (first drink).
function GuideTrail.setTarget(part: BasePart?, showTrail: boolean)
	target = part
	trailOn = showTrail
	if part then
		-- Unrotated invisible anchor straight above the station's real top: the ▼ marker sits on it.
		local he = halfExtents(part)
		anchor.CFrame = CFrame.new(part.Position + Vector3.new(0, he.Y + 0.5, 0))
	end
end

-- The part the "Next" marker is attached to (always upright, above the station's top).
function GuideTrail.anchor(): BasePart
	return anchor
end

function GuideTrail.init()
	folder = Instance.new("Folder")
	folder.Name = "BobaGuide"
	folder.Parent = workspace
	ring = decor("NextRing", Vector3.new(0.12, 6, 6))
	anchor = Instance.new("Part")
	anchor.Name = "MarkerAnchor"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Parent = folder
	for i = 1, MAX_DOTS do
		local dot = decor("TrailDot" .. i, Vector3.new(0.1, 0.9, 0.9))
		dot.Color = Theme.C("CreamLight")
		table.insert(dots, dot)
	end
	task.spawn(function()
		while true do
			local dt = task.wait(0.1)
			GuideTrail.step(dt)
		end
	end)
end

return GuideTrail
