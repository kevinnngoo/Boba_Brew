--!strict
-- Animated 3D cup in a ViewportFrame. Rebuilds from each drink snapshot and animates only
-- what is new: liquid pours up, pearls drop and bounce, ice tumbles, shaking blends layers,
-- the sealer presses the lid and the straw pops through.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CupBuilder = require(Shared.CupBuilder)
local Ingredients = require(Shared.Config.Ingredients)
local Theme = require(script.Parent.Theme)

local CupPreview = {}
-- 0.7.2: the player's equipped cup design (set from state by HUD); every preview and thumbnail wears it.
CupPreview.design = nil :: any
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

-- A thin ring that spreads and fades on the liquid surface (pours and drops).
local function splash(parent: Instance, y: number, color: Color3, delay: number)
	local ring = Instance.new("Part")
	ring.Name = "Splash"
	ring.Anchored = true
	ring.CanCollide = false
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.SmoothPlastic
	ring.Color = color:Lerp(Color3.new(1, 1, 1), 0.35)
	ring.Transparency = 1
	ring.Size = Vector3.new(0.05, 0.3, 0.3)
	ring.CFrame = CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Parent = parent
	tween(ring, 0.05, { Transparency = 0.3 }, nil, nil, delay)
	tween(ring, 0.45, { Size = Vector3.new(0.05, 2.1, 2.1) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, delay)
	tween(ring, 0.3, { Transparency = 1 }, nil, nil, delay + 0.2)
	task.delay(delay + 0.6, function()
		ring:Destroy()
	end)
end

-- Milk ribbon spiralling down into the drink and fading as it mixes.
local function milkSwirl(parent: Instance, top: number, bottom: number, color: Color3)
	local beads = {}
	for k = 1, 16 do
		local b = Instance.new("Part")
		b.Name = "Swirl"
		b.Anchored = true
		b.CanCollide = false
		b.Shape = Enum.PartType.Ball
		b.Material = Enum.Material.SmoothPlastic
		b.Color = color
		b.Size = Vector3.new(0.32, 0.32, 0.32)
		b.Transparency = 1
		b.Parent = parent
		beads[k] = b
	end
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		if t > 1.1 or not parent.Parent then
			conn:Disconnect()
			for _, b in beads do
				b:Destroy()
			end
			return
		end
		for k, b in beads do
			local u = math.clamp((t * 1.6) - k * 0.04, 0, 1) -- each bead trails the one before
			local a = u * math.pi * 3 + k * 0.4
			local r = 0.25 + u * 0.75
			b.Position = Vector3.new(math.cos(a) * r, top - u * (top - bottom) * 0.85, math.sin(a) * r)
			b.Transparency = if u <= 0 then 1 else 0.1 + u * 0.85
		end
	end)
end

-- A metal shaker drops over the cup, rattles, then lifts off to reveal the blended drink.
function CupPreview.shakerReveal(self: Preview)
	local model = self.model
	if not model or Theme.reducedMotion then
		return
	end
	local base = model.PrimaryPart
	local h = model:GetExtentsSize().Y
	local shell = Instance.new("Part")
	shell.Name = "Shaker"
	shell.Anchored = true
	shell.CanCollide = false
	shell.Shape = Enum.PartType.Cylinder
	shell.Material = Enum.Material.Metal
	shell.Color = Color3.fromRGB(214, 214, 222)
	shell.Reflectance = 0.2
	shell.Size = Vector3.new(h + 0.6, 2.6, 2.6)
	local home = CFrame.new(0, (h + 0.6) / 2 - 0.05, 0) * CFrame.Angles(0, 0, math.pi / 2)
	shell.CFrame = home + Vector3.new(0, 6, 0)
	shell.Parent = self.frame
	local cap = Instance.new("Part")
	cap.Name = "ShakerCap"
	cap.Anchored = true
	cap.CanCollide = false
	cap.Shape = Enum.PartType.Ball
	cap.Material = Enum.Material.Metal
	cap.Color = Color3.fromRGB(190, 190, 200)
	cap.Size = Vector3.new(1.4, 1.4, 1.4)
	cap.Parent = self.frame
	local pivot0 = model:GetPivot()
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		if t > 1.35 or not self.frame.Parent then
			if model.Parent then
				model:PivotTo(pivot0)
			end
			conn:Disconnect()
			shell:Destroy()
			cap:Destroy()
			return
		end
		local cf
		if t < 0.2 then -- drop on
			cf = home + Vector3.new(0, 6 * (1 - t / 0.2), 0)
		elseif t < 1.0 then -- rattle
			local k = (t - 0.2) / 0.8
			cf = home * CFrame.new(math.sin(t * 34) * 0.35 * (1 - k * 0.5), 0, 0) * CFrame.Angles(math.sin(t * 28) * 0.18, 0, 0)
		else -- lift off
			cf = home + Vector3.new(0, ((t - 1.0) / 0.35) ^ 2 * 8, 0)
		end
		shell.CFrame = cf
		cap.CFrame = cf * CFrame.new((h + 0.6) / 2, 0, 0)
		if base and model.Parent then
			model:PivotTo(if t >= 0.2 and t < 1.0 then pivot0 + Vector3.new(cf.Position.X, 0, 0) else pivot0)
		end
	end)
end

-- Finished drink: one quick turn and a sparkle (short, so making many drinks never drags).
function CupPreview.present(self: Preview, perfect: boolean?)
	local model = self.model
	if not model or Theme.reducedMotion then
		return
	end
	local pivot0 = model:GetPivot()
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		if t > 0.7 or not model.Parent then
			conn:Disconnect()
			if model.Parent then
				model:PivotTo(pivot0)
			end
			return
		end
		local e = 1 - (1 - t / 0.7) ^ 3
		-- Spin about the world Y axis through the cup's centre, plus a little hop.
		local c = pivot0.Position
		model:PivotTo(CFrame.new(c + Vector3.new(0, math.sin(e * math.pi) * 0.5, 0)) * CFrame.Angles(0, e * math.pi * 2, 0) * (pivot0 - c))
	end)
	self:sparkle(if perfect then 14 else 8)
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
	local model = CupBuilder.build(snapshot, { recipeId = recipeId, design = CupPreview.design })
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
	-- Was there already liquid before this step? (milk then swirls into it instead of pouring)
	local hadLiquid = snapshot.tea ~= nil and prev[snapshot.tea] == true
	for _, id in snapshot.addins do
		if prev[id] then
			hadLiquid = true
		end
	end
	local justSealed = newKeys.sealed and not prev.sealed
	local i = 0
	for _, p in model:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		local kind, key = p:GetAttribute("Kind"), p:GetAttribute("Key")
		if (kind == "cup" or kind == "sleeve") and not prev.cup then
			local t = p.CFrame
			p.CFrame = t + Vector3.new(0, 3, 0)
			tween(p, 0.45, { CFrame = t }, Enum.EasingStyle.Back)
		elseif kind == "layer" and not justShaken and typeof(key) == "string" and not prev[key] then
			local ing = Ingredients.ById[key]
			if ing and ing.style == "milk" and hadLiquid then
				-- Milk into an existing drink: a ribbon swirls down while the layer fades in.
				p.Transparency = 1
				tween(p, 0.9, { Transparency = p:GetAttribute("FinalT") or 0.08 }, nil, nil, 0.25)
				milkSwirl(model, p.Position.Y + p.Size.X / 2 + 0.6, p:GetAttribute("Bottom") or 0.2, p.Color)
			else
				pourUp(p, 0)
				splash(model, p.Position.Y + p.Size.X / 2, p.Color, 0.55)
			end
		elseif kind == "fruit" and typeof(key) == "string" and not prev[key] then
			i += 1
			dropIn(p, i * 0.06, 4)
		elseif (kind == "bead") and typeof(key) == "string" and not prev[key] then
			i += 1
			dropIn(p, i * 0.035, 4.5)
		elseif kind == "foam" and typeof(key) == "string" and not prev[key] then
			local full = p.Size
			p.Size = Vector3.new(full.X, 0.1, 0.1)
			tween(p, 0.5, { Size = full }, Enum.EasingStyle.Back)
		elseif kind == "streak" and typeof(key) == "string" and not prev[key] then
			-- Syrup drips down the inner wall: each stripe grows downward from the rim.
			local full, target = p.Size, p.CFrame
			local up = target.UpVector * (full.Y / 2)
			p.Size = Vector3.new(full.X, 0.05, full.Z)
			p.CFrame = target + up + Vector3.new(0, 1.2, 0)
			p.Transparency = 0.15
			i += 1
			tween(p, 0.9, { Size = full, CFrame = target }, Enum.EasingStyle.Sine, Enum.EasingDirection.In, i * 0.07)
		elseif kind == "ice" and snapshot.ice and not prev["ice:" .. snapshot.ice] then
			i += 1
			dropIn(p, i * 0.08, 5)
		elseif kind == "lid" and justSealed then
			local t = p.CFrame
			p.CFrame = t + Vector3.new(0, 2.2, 0)
			tween(p, 0.35, { CFrame = t }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
			-- The sealer plate presses the film on, then springs back up.
			local plate = Instance.new("Part")
			plate.Name = "SealerPlate"
			plate.Anchored = true
			plate.CanCollide = false
			plate.Material = Enum.Material.Metal
			plate.Color = Color3.fromRGB(200, 200, 210)
			plate.Size = Vector3.new(3.2, 0.35, 3.2)
			plate.CFrame = t + Vector3.new(0, 3, 0)
			plate.Parent = model
			tween(plate, 0.35, { CFrame = t + Vector3.new(0, 0.22, 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
			tween(plate, 0.3, { CFrame = t + Vector3.new(0, 4, 0), Transparency = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0.42)
			task.delay(0.8, function()
				plate:Destroy()
			end)
		elseif kind == "straw" and justSealed then
			local t = p.CFrame
			p.CFrame = t + Vector3.new(0, 5, 0)
			tween(p, 0.4, { CFrame = t }, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0.45)
		end
	end
	if justShaken then
		self:shakerReveal()
	end
	if justSealed then
		task.delay(0.9, function()
			if self.model == model then
				self:present(false)
			end
		end)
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
	local model = CupBuilder.build(snap, { recipeId = recipe.id, design = if silhouette then nil else CupPreview.design })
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
