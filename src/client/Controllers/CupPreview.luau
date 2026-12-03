--!strict
-- Animated 3D cup in a ViewportFrame. Rebuilds from each drink snapshot and animates only
-- what is new: liquid pours up, pearls drop and bounce, ice tumbles, shaking blends layers,
-- the sealer presses the lid and the straw pops through.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CupBuilder = require(Shared.CupBuilder)
local Theme = require(script.Parent.Theme)

local CupPreview = {}
CupPreview.__index = CupPreview

export type Preview = typeof(setmetatable({} :: {
	frame: ViewportFrame,
	camera: Camera,
	model: Model?,
	keys: { [string]: boolean },
	recipeId: string?,
	spin: number,
	conn: RBXScriptConnection?,
}, CupPreview))

local CENTER = Vector3.new(0, 2.4, 0)

function CupPreview.new(parent: Instance, size: UDim2): Preview
	local vf = Instance.new("ViewportFrame")
	vf.Name = "CupPreview"
	vf.Size = size
	vf.BackgroundColor3 = Theme.C("Cream")
	vf.Ambient = Color3.fromRGB(205, 195, 200)
	vf.LightColor = Color3.fromRGB(255, 246, 236)
	vf.LightDirection = Vector3.new(-0.6, -1, -0.8)
	Theme.corner(vf, 18)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 32
	cam.Parent = vf
	vf.CurrentCamera = cam
	vf.Parent = parent
	local self = setmetatable({ frame = vf, camera = cam, model = nil, keys = {}, recipeId = nil, spin = 0, conn = nil }, CupPreview)
	self:_placeCamera()
	self.conn = RunService.RenderStepped:Connect(function(dt)
		if vf.Visible and vf.Parent and not Theme.reducedMotion then
			self.spin += dt * 0.35
			self:_placeCamera()
		end
	end)
	return self
end

function CupPreview._placeCamera(self: Preview)
	local a = math.sin(self.spin) * 0.5
	local pos = CENTER + Vector3.new(math.sin(a) * 13, 4.2, math.cos(a) * 13)
	self.camera.CFrame = CFrame.lookAt(pos, CENTER)
end

local function tween(inst: Instance, t: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?, delay: number?)
	local tw = TweenService:Create(inst, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out, 0, false, delay or 0), props)
	tw:Play()
	return tw
end

-- Animate a vertical-cylinder layer growing up from its bottom.
local function pourUp(p: BasePart, delay: number)
	local full = p.Size
	local target = p.CFrame
	local bottom = p:GetAttribute("Bottom")
	if typeof(bottom) ~= "number" then
		return
	end
	p.Size = Vector3.new(0.01, full.Y, full.Z)
	p.CFrame = CFrame.new(0, bottom, 0) * (target - target.Position)
	tween(p, 0.6, { Size = full, CFrame = target }, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, delay)
	-- pour stream
	local stream = Instance.new("Part")
	stream.Anchored = true
	stream.Color = p.Color
	stream.Material = Enum.Material.SmoothPlastic
	stream.Size = Vector3.new(0.22, 3.4, 0.22)
	stream.CFrame = CFrame.new(-0.4, target.Position.Y + 2.6, 0)
	stream.Transparency = 1
	stream.Parent = p.Parent
	tween(stream, 0.12, { Transparency = 0.1 }, nil, nil, delay)
	task.delay(delay + 0.55, function()
		tween(stream, 0.2, { Transparency = 1 })
		task.delay(0.25, function()
			stream:Destroy()
		end)
	end)
end

local function dropIn(p: BasePart, delay: number, height: number)
	local target = p.CFrame
	p.CFrame = target + Vector3.new(0, height, 0)
	p.Transparency = 1
	local finalT = p:GetAttribute("FinalT") or 0
	tween(p, 0.05, { Transparency = finalT }, nil, nil, delay)
	tween(p, 0.55, { CFrame = target }, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out, delay)
end

function CupPreview.set(self: Preview, snapshot: any?, recipeId: string?, animate: boolean)
	local old = self.model
	if not snapshot or not snapshot.cup then
		if old then
			old:Destroy()
		end
		self.model = nil
		self.keys = {}
		return
	end
	local newKeys = CupBuilder.keys(snapshot)
	local model = CupBuilder.build(snapshot, { recipeId = recipeId })
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute("FinalT", d.Transparency)
		end
	end
	model.Parent = self.frame
	if old then
		old:Destroy()
	end
	self.model = model
	local prev = self.keys
	self.keys = newKeys
	if not animate or Theme.reducedMotion then
		return
	end

	local justShaken = newKeys.shaken and not prev.shaken
	local justSealed = newKeys.sealed and not prev.sealed
	local i = 0
	for _, p in model:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		local kind, key = p:GetAttribute("Kind"), p:GetAttribute("Key")
		if kind == "cup" and not prev.cup then
			local t = p.CFrame
			p.CFrame = t + Vector3.new(0, 3, 0)
			tween(p, 0.45, { CFrame = t }, Enum.EasingStyle.Back)
		elseif kind == "layer" and not justShaken and typeof(key) == "string" and not prev[key] then
			pourUp(p, 0)
		elseif (kind == "bead") and typeof(key) == "string" and not prev[key] then
			i += 1
			dropIn(p, i * 0.035, 4.5)
		elseif kind == "foam" and typeof(key) == "string" and not prev[key] then
			local full = p.Size
			p.Size = Vector3.new(full.X, 0.1, 0.1)
			tween(p, 0.5, { Size = full }, Enum.EasingStyle.Back)
		elseif kind == "streak" and typeof(key) == "string" and not prev[key] then
			p.Transparency = 1
			tween(p, 0.8, { Transparency = 0.15 }, nil, nil, 0.1)
		elseif kind == "ice" and snapshot.ice and not prev["ice:" .. snapshot.ice] then
			i += 1
			dropIn(p, i * 0.08, 5)
		elseif kind == "lid" and justSealed then
			local t = p.CFrame
			p.CFrame = t + Vector3.new(0, 2.2, 0)
			tween(p, 0.35, { CFrame = t }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		elseif kind == "straw" and justSealed then
			local t = p.CFrame
			p.CFrame = t + Vector3.new(0, 5, 0)
			tween(p, 0.4, { CFrame = t }, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0.45)
		end
	end
	if justShaken then
		self:shake(0.7)
	end
end

-- Wobble the whole cup (used per shake tap and when blending).
function CupPreview.shake(self: Preview, duration: number)
	local model = self.model
	if not model or Theme.reducedMotion then
		return
	end
	local base = model:GetPivot()
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		if t > duration or not model.Parent then
			conn:Disconnect()
			if model.Parent then
				model:PivotTo(base)
			end
			return
		end
		local k = 1 - t / duration
		model:PivotTo(base * CFrame.new(0, math.abs(math.sin(t * 30)) * 0.4 * k, 0) * CFrame.Angles(0, 0, math.sin(t * 40) * 0.25 * k))
	end)
end

-- Little UI sparkles around the preview for a perfect step / perfect drink.
function CupPreview.sparkle(self: Preview, count: number?)
	if Theme.reducedMotion then
		return
	end
	for k = 1, count or 8 do
		local s = Instance.new("TextLabel")
		s.BackgroundTransparency = 1
		s.Text = if k % 2 == 0 then "✦" else "✧"
		s.TextColor3 = if k % 3 == 0 then Theme.C("Gold") else Theme.C("Strawberry")
		s.TextSize = 26
		s.Size = UDim2.fromOffset(30, 30)
		s.AnchorPoint = Vector2.new(0.5, 0.5)
		s.Position = UDim2.fromScale(0.5, 0.5)
		s.ZIndex = 10
		s.Parent = self.frame
		local a = (k / (count or 8)) * math.pi * 2
		tween(s, 0.7, { Position = UDim2.fromScale(0.5 + math.cos(a) * 0.42, 0.5 + math.sin(a) * 0.42), TextTransparency = 1, Rotation = 90 }, Enum.EasingStyle.Quad)
		task.delay(0.75, function()
			s:Destroy()
		end)
	end
end

-- Static thumbnail of a recipe (for the recipe book).
function CupPreview.thumbnail(parent: Instance, recipe: any, size: UDim2, silhouette: boolean): ViewportFrame
	local vf = Instance.new("ViewportFrame")
	vf.Size = size
	vf.BackgroundColor3 = Theme.C("Cream")
	vf.Ambient = Color3.fromRGB(205, 195, 200)
	vf.LightDirection = Vector3.new(-0.6, -1, -0.8)
	Theme.corner(vf, 14)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 34
	cam.CFrame = CFrame.lookAt(CENTER + Vector3.new(4, 4, 12), CENTER)
	cam.Parent = vf
	vf.CurrentCamera = cam
	local snap = {
		cup = "cup_regular",
		tea = recipe.tea,
		addins = recipe.addins,
		toppings = recipe.toppings,
		ice = "regular",
		shaken = true,
		sealed = true,
	}
	local model = CupBuilder.build(snap, { recipeId = recipe.id })
	if silhouette then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Color = Color3.fromRGB(190, 175, 170)
				d.Material = Enum.Material.SmoothPlastic
			end
		end
	end
	model.Parent = vf
	vf.Parent = parent
	return vf
end

function CupPreview.destroy(self: Preview)
	if self.conn then
		self.conn:Disconnect()
	end
	self.frame:Destroy()
end

return CupPreview
