--!strict
-- Builds the village and six player shops procedurally from Roblox parts (no free models),
-- and assigns shops to players. Layout coordinates are documented in docs/ARCHITECTURE.md.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)
local Themes = require(Shared.Config.Themes)
local Furniture = require(Shared.Config.Furniture)
local CafeLayout = require(Shared.Config.CafeLayout)
local FurnitureLogic = require(Shared.Logic.FurnitureLogic)
local FurnitureBuilder = require(Shared.FurnitureBuilder)
local Recipes = require(Shared.Config.Recipes)
local Ingredients = require(Shared.Config.Ingredients)
local Util = require(Shared.Util)
local C = Util.color

local WorldService = {}

export type Plot = {
	id: number,
	model: Model,
	origin: CFrame,
	owner: Player?,
	stations: { [string]: BasePart },
	queueCF: CFrame,
	approachCF: CFrame,
	spawnCF: CFrame,
	customerSpawnCF: CFrame,
	seatCFs: { CFrame },
	baseSeatCount: number,
	tier2Seats: { CFrame },
	pickupCF: CFrame,
	staffPosts: { [string]: CFrame },
	sign: TextLabel,
	menu: TextLabel,
	menuList: Frame,
	cosmetics: { [string]: Instance },
	accent: string,
}

local plots: { Plot } = {}
local byPlayer: { [Player]: Plot } = {}
local ACCENTS = { Palette.Strawberry, Palette.Matcha, Palette.Taro, Palette.Cream, Palette.Blossom, Palette.Sky, Palette.Gold, Palette.Matcha }
-- 0.7.0: 8 shops (two rows of four, 64 studs apart) for 8-player servers. Plot ids 1-4 north, 5-8 south.
local PLOT_POS = {
	{ Vector3.new(-96, 0, -74), 0 }, { Vector3.new(-32, 0, -74), 0 }, { Vector3.new(32, 0, -74), 0 }, { Vector3.new(96, 0, -74), 0 },
	{ Vector3.new(-96, 0, 74), math.pi }, { Vector3.new(-32, 0, 74), math.pi }, { Vector3.new(32, 0, 74), math.pi }, { Vector3.new(96, 0, 74), math.pi },
}
local STREAM_X = 176

-- ---------------------------------------------------------------- builder helpers
local function newPart(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

-- Vertical cylinder of height h, diameter d, centered at cf.
local function vcyl(parent: Instance, h: number, d: number, cf: CFrame, color: Color3, material: Enum.Material?): Part
	return newPart(parent, Vector3.new(h, d, d), cf * CFrame.Angles(0, 0, math.pi / 2), color, material, Enum.PartType.Cylinder)
end

local function ball(parent: Instance, d: number, cf: CFrame, color: Color3, material: Enum.Material?): Part
	return newPart(parent, Vector3.new(d, d, d), cf, color, material, Enum.PartType.Ball)
end

local function decor(p: BasePart)
	p.CanCollide = false
	p.CastShadow = false
	p.CanQuery = false
end

local function surfaceText(p: BasePart, face: Enum.NormalId, text: string, textColor: Color3, bg: Color3?): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.3
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = if bg then 0 else 1
	label.BackgroundColor3 = bg or Color3.new(1, 1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = textColor
	label.Text = text
	label.TextWrapped = true
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.06, 0)
	pad.PaddingRight = UDim.new(0.06, 0)
	pad.PaddingTop = UDim.new(0.1, 0)
	pad.PaddingBottom = UDim.new(0.1, 0)
	pad.Parent = label
	label.Parent = gui
	return label
end

-- The shop's chalkboard menu (playtest: plain text looked flat). Returns the title label and
-- the list frame that setMenu fills.
local function menuBoard(board: BasePart): (TextLabel, Frame)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.15
	gui.Parent = board
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = 1
	local pad = Instance.new("UIPadding", frame)
	pad.PaddingLeft = UDim.new(0, 22)
	pad.PaddingRight = UDim.new(0, 22)
	pad.PaddingTop = UDim.new(0, 12)
	pad.PaddingBottom = UDim.new(0, 12)
	frame.Parent = gui
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0, 46)
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = C(Palette.Gold)
	title.Text = "☕ Menu ☕"
	title.Parent = frame
	local rule = Instance.new("Frame")
	rule.BackgroundColor3 = C(Palette.Strawberry)
	rule.BorderSizePixel = 0
	rule.Position = UDim2.new(0.15, 0, 0, 50)
	rule.Size = UDim2.new(0.7, 0, 0, 3)
	rule.Parent = frame
	local list = Instance.new("Frame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromOffset(0, 60)
	list.Size = UDim2.new(1, 0, 1, -60)
	list.Parent = frame
	return title, list
end

local function light(p: BasePart, range: number, brightness: number, color: Color3?)
	local l = Instance.new("PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Color = color or Color3.fromRGB(255, 214, 170)
	l.Shadows = false
	l:SetAttribute("Lamp", brightness) -- AtmosphereService brightens lamps at night
	l.Parent = p
end

-- ---------------------------------------------------------------- village props
local function cherryTree(parent: Instance, pos: Vector3, scale: number)
	local m = Instance.new("Model")
	m.Name = "CherryTree"
	local trunk = vcyl(m, 7 * scale, 1.3 * scale, CFrame.new(pos + Vector3.new(0, 3.5 * scale, 0)), C(Palette.WoodDark), Enum.Material.Wood)
	trunk.CanCollide = true
	local top = pos + Vector3.new(0, 7.5 * scale, 0)
	local pinks = { C(Palette.Blossom), C(Palette.Strawberry), Color3.fromRGB(252, 214, 227) }
	local offsets = { Vector3.new(0, 1, 0), Vector3.new(2.4, -0.3, 1), Vector3.new(-2.2, -0.2, 1.4), Vector3.new(0.5, 0, -2.4), Vector3.new(-1, 2, -0.8) }
	for i, o in offsets do
		local b = ball(m, (5.5 - (i % 2)) * scale, CFrame.new(top + o * scale), pinks[(i % #pinks) + 1], Enum.Material.SmoothPlastic)
		decor(b)
	end
	m.Parent = parent
end

local function lanternPost(parent: Instance, pos: Vector3, color: Color3)
	local m = Instance.new("Model")
	m.Name = "Lantern"
	vcyl(m, 8, 0.5, CFrame.new(pos + Vector3.new(0, 4, 0)), C(Palette.WoodDark), Enum.Material.Wood)
	newPart(m, Vector3.new(2.4, 0.4, 0.4), CFrame.new(pos + Vector3.new(0.9, 8, 0)), C(Palette.WoodDark), Enum.Material.Wood)
	local lamp = newPart(m, Vector3.new(1.3, 1.8, 1.3), CFrame.new(pos + Vector3.new(1.8, 6.9, 0)), color)
	lamp.Material = Enum.Material.SmoothPlastic
	decor(lamp)
	light(lamp, 14, 0.9)
	newPart(m, Vector3.new(1.5, 0.25, 1.5), CFrame.new(pos + Vector3.new(1.8, 7.9, 0)), C(Palette.WoodDark))
	m.Parent = parent
end

local function bench(parent: Instance, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "Bench"
	newPart(m, Vector3.new(6, 0.4, 2), cf * CFrame.new(0, 1.6, 0), C(Palette.Wood), Enum.Material.Wood)
	newPart(m, Vector3.new(6, 1.6, 0.35), cf * CFrame.new(0, 2.7, -0.9), C(Palette.Wood), Enum.Material.Wood)
	for _, x in { -2.6, 2.6 } do
		newPart(m, Vector3.new(0.4, 1.5, 1.8), cf * CFrame.new(x, 0.75, 0), C(Palette.WoodDark), Enum.Material.Wood)
	end
	m.Parent = parent
end

local function flowerBed(parent: Instance, cf: CFrame, w: number)
	local m = Instance.new("Model")
	m.Name = "FlowerBed"
	newPart(m, Vector3.new(w, 1, 2.4), cf * CFrame.new(0, 0.5, 0), C(Palette.Wood), Enum.Material.Wood)
	newPart(m, Vector3.new(w - 0.4, 0.3, 2), cf * CFrame.new(0, 1.05, 0), Color3.fromRGB(120, 92, 70), Enum.Material.Ground)
	local colors = { C(Palette.Strawberry), C(Palette.Taro), C(Palette.Gold), Color3.new(1, 1, 1) }
	for i = 1, math.floor(w / 1.2) do
		local x = -w / 2 + 0.6 + (i - 1) * 1.2
		local b = ball(m, 0.8, cf * CFrame.new(x, 1.6, (i % 2) * 0.6 - 0.3), colors[(i % #colors) + 1])
		decor(b)
	end
	m.Parent = parent
end

local function buildLighting()
	-- Playtest feedback (0.4.2): the old settings looked washed-out and glaring (bright sun +
	-- heavy haze + high ambient on near-white walls). Softer sun, slight negative exposure, less
	-- haze, a little desaturation and more contrast keep the pastels readable instead of neon.
	Lighting.ClockTime = 15.2
	Lighting.Brightness = 1.6
	Lighting.ExposureCompensation = -0.25
	Lighting.Ambient = Color3.fromRGB(96, 88, 96)
	Lighting.OutdoorAmbient = Color3.fromRGB(138, 126, 130)
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.25
	Lighting.GeographicLatitude = 30
	local atmo = Instance.new("Atmosphere")
	atmo.Density = 0.3
	atmo.Haze = 0.4
	atmo.Glare = 0
	atmo.Color = Color3.fromRGB(236, 222, 222)
	atmo.Decay = Color3.fromRGB(200, 176, 186)
	atmo.Parent = Lighting
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Saturation = -0.12
	cc.Contrast = 0.1
	cc.Brightness = -0.02
	cc.TintColor = Color3.fromRGB(255, 250, 246)
	cc.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.12
	bloom.Size = 18
	bloom.Threshold = 2.2
	bloom.Parent = Lighting
end

-- ---------------------------------------------------------------- plaza (0.7.0)
-- Real buildings around the plaza. Each has a prompt (tag "BobaPlaza", attribute Menu) that opens
-- a menu on the client: you can browse and shop from the plaza, and still from the HUD buttons.
local PLAZA_SHOPS = {
	{ name = "Ingredient Market", menu = "market", action = "Browse ingredients", pos = Vector3.new(-80, 0, -20), yaw = math.pi / 2, color = Palette.Matcha, awning = Palette.CreamLight },
	{ name = "Recipe Library", menu = "recipes", action = "Read recipes", pos = Vector3.new(-80, 0, 20), yaw = math.pi / 2, color = Palette.Taro, awning = Palette.Cream },
	{ name = "Furniture Showroom", menu = "themes", action = "Shop furniture", pos = Vector3.new(80, 0, -20), yaw = -math.pi / 2, color = Palette.Strawberry, awning = Palette.CreamLight },
	{ name = "Equipment Store", menu = "upgrades", action = "Shop upgrades", pos = Vector3.new(80, 0, 20), yaw = -math.pi / 2, color = Palette.Sky, awning = Palette.Cream },
}

local function plazaPrompt(p: BasePart, menu: string, action: string, object: string)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PlazaPrompt"
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.Parent = p
	p:SetAttribute("Menu", menu)
	CollectionService:AddTag(p, "BobaPlaza")
end

local function plazaShop(parent: Instance, def: any)
	local cf = CFrame.new(def.pos) * CFrame.Angles(0, def.yaw, 0) -- local +Z faces the plaza
	local m = Instance.new("Model")
	m.Name = def.name
	newPart(m, Vector3.new(24, 13, 14), cf * CFrame.new(0, 6.5, 0), C(Palette.CreamLight), Enum.Material.Plaster)
	newPart(m, Vector3.new(26, 1.2, 16), cf * CFrame.new(0, 13.6, 0), C(def.color))
	-- Striped awning over the shop window
	for i = -5, 5 do
		local stripe = newPart(m, Vector3.new(2.2, 0.3, 4), cf * CFrame.new(i * 2.2, 9.2, 8.4) * CFrame.Angles(math.rad(-18), 0, 0), C(if i % 2 == 0 then def.color else def.awning))
		decor(stripe)
	end
	local sign = newPart(m, Vector3.new(16, 2.6, 0.5), cf * CFrame.new(0, 11.3, 7.3), C(Palette.Wood), Enum.Material.Wood)
	surfaceText(sign, Enum.NormalId.Back, def.name, C(Palette.CreamLight))
	newPart(m, Vector3.new(5, 7.5, 0.4), cf * CFrame.new(0, 3.75, 7.1), C(Palette.WoodDark), Enum.Material.Wood)
	for _, x in { -7.5, 7.5 } do
		local win = newPart(m, Vector3.new(6, 4.5, 0.3), cf * CFrame.new(x, 5, 7.1), C(Palette.Sky), Enum.Material.Glass)
		win.Transparency = 0.3
		-- Flower box under each window
		newPart(m, Vector3.new(6, 0.8, 1), cf * CFrame.new(x, 2.4, 7.6), C(Palette.Wood), Enum.Material.Wood)
		for k = -2, 2 do
			local bloom = ball(m, 0.7, cf * CFrame.new(x + k * 1.1, 3.0, 7.6), C(if k % 2 == 0 then Palette.Strawberry else Palette.Blossom))
			decor(bloom)
		end
	end
	-- The prompt sits on a little welcome mat in front of the door.
	local mat = newPart(m, Vector3.new(5, 0.2, 3), cf * CFrame.new(0, 0.2, 9.5), C(def.color))
	mat.Name = "Mat"
	mat.CanCollide = false
	plazaPrompt(mat, def.menu, def.action, def.name)
	m.Parent = parent
end

local function buildPlaza(village: Instance)
	local plaza = Instance.new("Folder")
	plaza.Name = "PlazaShops"
	plaza.Parent = village
	for _, def in PLAZA_SHOPS do
		plazaShop(plaza, def)
	end

	-- Daily specials chalkboard (the client writes each player's own special on it).
	local board = Instance.new("Model")
	board.Name = "SpecialsBoard"
	local bcf = CFrame.new(0, 0, -24) -- faces +Z: toward the spawn and the fountain
	for _, x in { -3.2, 3.2 } do
		vcyl(board, 6, 0.5, bcf * CFrame.new(x, 3, 0), C(Palette.WoodDark), Enum.Material.Wood)
	end
	local slate = newPart(board, Vector3.new(7, 4.4, 0.4), bcf * CFrame.new(0, 4.4, 0), Color3.fromRGB(58, 70, 62), Enum.Material.Slate)
	slate.Name = "Slate"
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Specials"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	local body = Instance.new("TextLabel")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromScale(0.05, 0.06)
	body.Size = UDim2.fromScale(0.9, 0.88)
	body.Font = Enum.Font.Gotham
	body.TextScaled = true
	body.TextWrapped = true
	body.TextColor3 = C(Palette.CreamLight)
	body.Text = "⭐ Today's Special\nCheck your café's menu board!"
	body.Parent = gui
	gui.Parent = slate
	CollectionService:AddTag(slate, "BobaSpecialsBoard")
	board.Parent = plaza

	-- Leaderboard corner (east): this server's busiest baristas (PlazaService fills it in).
	local lb = Instance.new("Model")
	lb.Name = "Leaderboard"
	local lcf = CFrame.new(140, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0)
	newPart(lb, Vector3.new(16, 1, 8), lcf * CFrame.new(0, 0.5, 0), C(Palette.CreamLight), Enum.Material.Limestone)
	for _, x in { -6.5, 6.5 } do
		vcyl(lb, 11, 0.8, lcf * CFrame.new(x, 6, -2), C(Palette.WoodDark), Enum.Material.Wood)
	end
	local panel = newPart(lb, Vector3.new(12, 8, 0.5), lcf * CFrame.new(0, 7, -2), C(Palette.Cream), Enum.Material.SmoothPlastic)
	panel.Name = "Panel"
	local lgui = Instance.new("SurfaceGui")
	lgui.Name = "Board"
	lgui.Face = Enum.NormalId.Back
	lgui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	lgui.PixelsPerStud = 30
	lgui.LightInfluence = 0
	local rows = Instance.new("TextLabel")
	rows.Name = "Rows"
	rows.BackgroundTransparency = 1
	rows.Position = UDim2.fromScale(0.06, 0.06)
	rows.Size = UDim2.fromScale(0.88, 0.88)
	rows.Font = Enum.Font.GothamBold
	rows.TextScaled = true
	rows.TextXAlignment = Enum.TextXAlignment.Left
	rows.TextYAlignment = Enum.TextYAlignment.Top
	rows.TextColor3 = C(Palette.Ink)
	rows.Text = "🏆 Top Baristas (this server)\nServe drinks to get on the board!"
	rows.Parent = lgui
	lgui.Parent = panel
	local cup = ball(lb, 2.6, lcf * CFrame.new(0, 12.4, -2), C(Palette.Gold), Enum.Material.SmoothPlastic)
	decor(cup)
	lb.Parent = plaza
	WorldService.leaderboardRows = rows

	-- Festival stage (west): bunting and a sign. Honest label: festivals come in a later update.
	local st = Instance.new("Model")
	st.Name = "FestivalStage"
	local scf = CFrame.new(-140, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
	newPart(st, Vector3.new(22, 1.6, 12), scf * CFrame.new(0, 0.8, 0), C(Palette.Wood), Enum.Material.WoodPlanks)
	for _, x in { -10, 10 } do
		vcyl(st, 10, 0.7, scf * CFrame.new(x, 5, -5), C(Palette.Strawberry), Enum.Material.SmoothPlastic)
	end
	newPart(st, Vector3.new(22, 0.6, 0.6), scf * CFrame.new(0, 10, -5), C(Palette.Strawberry))
	local colors = { Palette.Strawberry, Palette.Gold, Palette.Matcha, Palette.Sky, Palette.Taro }
	for k = 0, 9 do
		local flag = newPart(st, Vector3.new(1.4, 1.4, 0.15), scf * CFrame.new(-9 + k * 2, 9.2, -5) * CFrame.Angles(0, 0, math.pi / 4), C(colors[k % #colors + 1]))
		decor(flag)
	end
	local ssign = newPart(st, Vector3.new(12, 2.4, 0.4), scf * CFrame.new(0, 3.6, -5.6), C(Palette.CreamLight))
	surfaceText(ssign, Enum.NormalId.Back, "🎪 Festival Stage · coming soon", C(Palette.Ink))
	st.Parent = plaza

	-- Outdoor seating between the plaza and the shop rows.
	for _, x in { -56, 56 } do
		for _, z in { -32, 32 } do
			local t = Instance.new("Model")
			t.Name = "PlazaTable"
			vcyl(t, 0.3, 4, CFrame.new(x, 2.6, z), C(Palette.CreamLight), Enum.Material.SmoothPlastic)
			vcyl(t, 2.5, 0.5, CFrame.new(x, 1.3, z), C(Palette.WoodDark), Enum.Material.Wood)
			vcyl(t, 7.5, 0.25, CFrame.new(x, 4.6, z), C(Palette.WoodDark), Enum.Material.Wood)
			local top = vcyl(t, 0.4, 7, CFrame.new(x, 8.3, z), C(if x < 0 then Palette.Strawberry else Palette.Matcha), Enum.Material.Fabric)
			decor(top)
			for _, dx in { -2.6, 2.6 } do
				newPart(t, Vector3.new(1.6, 1.6, 1.6), CFrame.new(x + dx, 0.8, z), C(Palette.Wood), Enum.Material.Wood)
			end
			t.Parent = plaza
		end
	end
end

local function buildVillage(root: Instance)
	local village = Instance.new("Folder")
	village.Name = "Village"
	village.Parent = root

	local ground = newPart(village, Vector3.new(640, 2, 640), CFrame.new(0, -1, 0), C(Palette.Grass), Enum.Material.Grass)
	ground.Name = "Ground"

	-- Central plaza
	local plaza = vcyl(village, 0.2, 96, CFrame.new(0, 0.1, 0), C(Palette.Stone), Enum.Material.Cobblestone)
	plaza.Name = "Plaza"
	vcyl(village, 0.22, 60, CFrame.new(0, 0.11, 0), Color3.fromRGB(230, 222, 210), Enum.Material.Cobblestone)
	-- Paths to each row of shops and to east/west districts
	newPart(village, Vector3.new(262, 0.2, 10), CFrame.new(0, 0.1, -52), C(Palette.Stone), Enum.Material.Cobblestone)
	newPart(village, Vector3.new(262, 0.2, 10), CFrame.new(0, 0.1, 52), C(Palette.Stone), Enum.Material.Cobblestone)
	for _, x in { -96, 96 } do
		newPart(village, Vector3.new(8, 0.2, 104), CFrame.new(x, 0.1, 0), C(Palette.Stone), Enum.Material.Cobblestone)
	end
	-- Inner shops: short paths from the shop row into the plaza ring (they stop at its edge).
	for _, x in { -32, 32 } do
		for _, z in { -44, 44 } do
			newPart(village, Vector3.new(8, 0.2, 17), CFrame.new(x, 0.1, z), C(Palette.Stone), Enum.Material.Cobblestone)
		end
	end
	newPart(village, Vector3.new(300, 0.2, 10), CFrame.new(0, 0.1, 0), C(Palette.Stone), Enum.Material.Cobblestone)

	-- Fountain
	local f = Instance.new("Model")
	f.Name = "Fountain"
	vcyl(f, 2, 18, CFrame.new(0, 1, 0), C(Palette.CreamLight), Enum.Material.Limestone)
	local water = vcyl(f, 0.3, 16, CFrame.new(0, 1.9, 0), Color3.fromRGB(150, 205, 230), Enum.Material.Glass)
	water.Transparency = 0.3
	vcyl(f, 6, 2.2, CFrame.new(0, 4, 0), C(Palette.CreamLight), Enum.Material.Limestone)
	vcyl(f, 1, 8, CFrame.new(0, 7, 0), C(Palette.Strawberry), Enum.Material.SmoothPlastic)
	local w2 = vcyl(f, 0.2, 7, CFrame.new(0, 7.6, 0), Color3.fromRGB(150, 205, 230), Enum.Material.Glass)
	w2.Transparency = 0.3
	local topper = ball(f, 2.2, CFrame.new(0, 8.6, 0), C(Palette.Taro))
	decor(topper)
	f.Parent = village

	-- Ring of trees, benches and lanterns around the plaza
	for i = 0, 7 do
		local a = i * math.pi / 4 + math.pi / 8
		local p = Vector3.new(math.cos(a) * 40, 0, math.sin(a) * 40)
		cherryTree(village, p, 1)
		local b = Vector3.new(math.cos(a) * 33, 0, math.sin(a) * 33)
		bench(village, CFrame.lookAt(b, Vector3.zero) * CFrame.Angles(0, math.pi, 0))
		local l = Vector3.new(math.cos(a + math.pi / 8) * 46, 0, math.sin(a + math.pi / 8) * 46)
		lanternPost(village, l, if i % 2 == 0 then C(Palette.Strawberry) else C(Palette.Cream))
	end

	-- Trees and flower beds framing the shop rows
	for _, x in { -128, -64, 0, 64, 128 } do
		for _, z in { -74, 74 } do
			cherryTree(village, Vector3.new(x, 0, z), 1.15)
		end
	end
	for _, z in { -46, 46 } do
		for _, x in { -128, -64, 64, 128 } do
			flowerBed(village, CFrame.new(x, 0, z), 10)
		end
	end

	-- Stream + bridge on the east side
	local stream = newPart(village, Vector3.new(14, 0.3, 640), CFrame.new(STREAM_X, 0.05, 0), Color3.fromRGB(150, 205, 230), Enum.Material.Glass)
	stream.Transparency = 0.15
	stream.CanCollide = false
	local bridge = Instance.new("Model")
	bridge.Name = "Bridge"
	for i = -3, 3 do
		local h = 1.6 - (i * i) * 0.12
		newPart(bridge, Vector3.new(2.6, 0.6, 9), CFrame.new(STREAM_X + i * 2.4, h, 0) * CFrame.Angles(0, 0, -i * 0.08), C(Palette.Wood), Enum.Material.WoodPlanks)
	end
	for _, z in { -4.6, 4.6 } do
		newPart(bridge, Vector3.new(17, 0.4, 0.4), CFrame.new(STREAM_X, 3.8, z), C(Palette.Strawberry))
		for i = -3, 3, 2 do
			newPart(bridge, Vector3.new(0.4, 2.8, 0.4), CFrame.new(STREAM_X + i * 2.4, 2.6, z), C(Palette.Strawberry))
		end
	end
	bridge.Parent = village

	buildPlaza(village)

	local welcome = newPart(village, Vector3.new(22, 4, 0.6), CFrame.new(0, 12.5, 22) * CFrame.Angles(0, math.pi, 0), C(Palette.Strawberry))
	surfaceText(welcome, Enum.NormalId.Front, "Welcome to Boba Bay!", C(Palette.CreamLight))
	for _, x in { -10, 10 } do
		vcyl(village, 12, 0.8, CFrame.new(x, 6, 22), C(Palette.WoodDark), Enum.Material.Wood)
	end
end

-- ---------------------------------------------------------------- shops
local STATION_INFO = {
	Brewer = { action = "Brew Tea", object = "Tea Brewer" },
	Mixins = { action = "Add Milk & Fruit", object = "Mix-in Fridge" },
	Toppings = { action = "Add Toppings", object = "Topping Bar" },
	IceSugar = { action = "Ice & Sweetness", object = "Ice & Sugar" },
	ShakeSeal = { action = "Shake & Seal", object = "Shaker & Sealer" },
	Counter = { action = "Serve Drink", object = "Order Counter" },
}

local function stationPrompt(p: BasePart, station: string, plotId: number)
	local info = STATION_INFO[station]
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "StationPrompt"
	prompt.ActionText = info.action
	prompt.ObjectText = info.object
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.Parent = p
	p:SetAttribute("Station", station)
	p:SetAttribute("PlotId", plotId)
	CollectionService:AddTag(p, "BobaStation")
end

local function buildShop(root: Instance, id: number, origin: CFrame, accentHex: string): Plot
	local accent = C(accentHex)
	local model = Instance.new("Model")
	model.Name = "Plot" .. id
	model:SetAttribute("PlotId", id)
	model:SetAttribute("OwnerUserId", 0)
	model:SetAttribute("Origin", origin) -- the client places furniture ghosts in plot space
	local function at(x: number, y: number, z: number): CFrame
		return origin * CFrame.new(x, y, z)
	end
	local wood, woodDark, cream = C(Palette.Wood), C(Palette.WoodDark), C(Palette.CreamLight)
	-- Tag parts that shop themes recolor.
	local function R(p: BasePart, role: string): BasePart
		p:SetAttribute("ThemeRole", role)
		return p
	end

	-- Floor, walls, roof
	R(newPart(model, Vector3.new(32, 1, 24), at(0, 0.5, -2), Color3.fromRGB(214, 174, 138), Enum.Material.WoodPlanks), "floor").Name = "Floor"
	R(newPart(model, Vector3.new(32, 12, 1), at(0, 6.5, -14), cream, Enum.Material.Plaster), "wall")
	R(newPart(model, Vector3.new(32, 1.2, 1.2), at(0, 2, -13.4), wood, Enum.Material.Wood), "trim")
	for _, x in { -16, 16 } do
		R(newPart(model, Vector3.new(1, 4, 24), at(x, 2.5, -2), cream, Enum.Material.Plaster), "wall")
		R(newPart(model, Vector3.new(1, 3, 24), at(x, 11, -2), cream, Enum.Material.Plaster), "wall")
		R(newPart(model, Vector3.new(1, 5, 4), at(x, 7, -12), cream, Enum.Material.Plaster), "wall")
		R(newPart(model, Vector3.new(1, 5, 4), at(x, 7, 8), cream, Enum.Material.Plaster), "wall")
		local win = newPart(model, Vector3.new(0.3, 5, 16), at(x, 7, -2), C(Palette.Sky), Enum.Material.Glass)
		win.Transparency = 0.55
		win:SetAttribute("NightGlow", true) -- AtmosphereService warms windows after dark
		R(newPart(model, Vector3.new(1.3, 0.5, 24), at(x, 4.6, -2), wood, Enum.Material.Wood), "trim")
	end
	R(newPart(model, Vector3.new(34, 1, 26), at(0, 13, -2), woodDark, Enum.Material.Wood), "roof")
	R(newPart(model, Vector3.new(30, 0.6, 22), at(0, 12.3, -2), cream, Enum.Material.Plaster), "wall")
	-- Striped awning
	for i = 0, 7 do
		local stripe = newPart(model, Vector3.new(4, 0.4, 6), at(-14 + i * 4, 11.2, 12) * CFrame.Angles(math.rad(22), 0, 0),
			if i % 2 == 0 then accent else cream)
		R(stripe, if i % 2 == 0 then "accent" else "awning")
		decor(stripe)
	end
	-- Front sign
	local signPart = R(newPart(model, Vector3.new(18, 3.2, 0.6), at(0, 15.2, 10.6), wood, Enum.Material.Wood), "trim")
	-- Text goes on the +Z face (NormalId.Back): customers approach from +Z. NormalId.Front is -Z.
	local sign = surfaceText(signPart, Enum.NormalId.Back, "Open Boba Shop", cream)
	R(vcyl(model, 0.6, 3.6, at(-9.6, 15.2, 10.6), accent), "accent")
	R(vcyl(model, 0.6, 3.6, at(9.6, 15.2, 10.6), accent), "accent")

	-- Interior lanterns
	for _, x in { -8, 0, 8 } do
		local lamp = ball(model, 1.6, at(x, 10.4, -3), if x == 0 then accent else C(Palette.Cream))
		decor(lamp)
		light(lamp, 16, 0.7)
		local cord = newPart(model, Vector3.new(0.12, 1.4, 0.12), at(x, 11.6, -3), woodDark)
		decor(cord)
	end

	-- Menu board on the back wall
	-- Sits right of the tall Mix-in Fridge (x -6..-1) so the fridge never hides it.
	local board = newPart(model, Vector3.new(10, 6, 0.4), at(5, 8, -13.3), Color3.fromRGB(70, 62, 58), Enum.Material.Slate)
	local menu, menuList = menuBoard(board)
	newPart(model, Vector3.new(10.6, 0.4, 0.6), at(5, 11.2, -13.3), wood, Enum.Material.Wood)

	local stations: { [string]: BasePart } = {}
	local function cabinet(x: number, z: number, w: number, d: number, yaw: number?): CFrame
		local cf = at(x, 0, z) * CFrame.Angles(0, yaw or 0, 0)
		newPart(model, Vector3.new(w, 3.4, d), cf * CFrame.new(0, 2.7, 0), wood, Enum.Material.Wood)
		newPart(model, Vector3.new(w + 0.3, 0.3, d + 0.3), cf * CFrame.new(0, 4.55, 0), cream, Enum.Material.Marble)
		return cf * CFrame.new(0, 4.7, 0)
	end

	-- Brewer: kettle + tea tins + cup stack
	do
		local top = cabinet(-10.5, -10, 6, 4)
		local kettle = vcyl(model, 2.2, 2.4, top * CFrame.new(-1.2, 1.1, 0), Color3.fromRGB(235, 235, 240), Enum.Material.Metal)
		local spout = newPart(model, Vector3.new(1.2, 0.35, 0.35), top * CFrame.new(0.2, 1.5, 0) * CFrame.Angles(0, 0, math.rad(30)), Color3.fromRGB(220, 220, 228), Enum.Material.Metal)
		decor(spout)
		ball(model, 0.6, top * CFrame.new(-1.2, 2.4, 0), accent)
		for i, col in { "#9A5B34", "#C9D98A", "#7FA35B" } do
			vcyl(model, 1, 0.8, top * CFrame.new(1 + (i - 1) * 0.9, 0.5, 1), C(col))
		end
		for i = 0, 3 do
			local cup = vcyl(model, 0.5, 1.2, top * CFrame.new(2.1, 0.25 + i * 0.35, -0.9), Color3.new(1, 1, 1))
			cup.Transparency = 0.3
		end
		kettle.Name = "Brewer"
		stationPrompt(kettle, "Brewer", id)
		stations.Brewer = kettle
	end
	-- Mixins fridge
	do
		local cf = at(-3.5, 0, -11.5)
		local body = newPart(model, Vector3.new(5, 8.5, 3), cf * CFrame.new(0, 5.25, 0), Color3.fromRGB(245, 245, 250), Enum.Material.SmoothPlastic)
		local door = newPart(model, Vector3.new(4.4, 7.6, 0.2), cf * CFrame.new(0, 5.25, 1.55), C(Palette.Sky), Enum.Material.Glass)
		door.Transparency = 0.45
		for row = 0, 2 do
			for col = 0, 3 do
				local colors = { "#FBF6EC", "#F48FA8", "#B79BDD", "#FFC857", "#7A4A2A", "#FFB38A" }
				local b = vcyl(model, 1.2, 0.7, cf * CFrame.new(-1.5 + col, 2.6 + row * 2.4, 0.9), C(colors[(row * 4 + col) % #colors + 1]))
				decor(b)
			end
		end
		R(newPart(model, Vector3.new(5.2, 0.6, 3.2), cf * CFrame.new(0, 9.7, 0), accent), "accent")
		body.Name = "Mixins"
		stationPrompt(body, "Mixins", id)
		stations.Mixins = body
	end
	-- Topping bar
	do
		local top = cabinet(3.5, -10, 6, 4)
		local tubColors = { "#3B2418", "#FF6F91", "#FFB627", "#F4F1DE" }
		local first: BasePart? = nil
		for i, col in tubColors do
			local tub = vcyl(model, 0.9, 1.25, top * CFrame.new(-2.1 + (i - 1) * 1.4, 0.45, 0), Color3.fromRGB(240, 240, 245))
			local fill = vcyl(model, 0.2, 1.05, top * CFrame.new(-2.1 + (i - 1) * 1.4, 0.85, 0), C(col))
			decor(fill)
			first = first or tub
		end
		local scoop = newPart(model, Vector3.new(0.25, 0.25, 2), top * CFrame.new(1.8, 1.2, 0.8) * CFrame.Angles(math.rad(35), 0, 0), C(Palette.Strawberry))
		decor(scoop)
		local hit = newPart(model, Vector3.new(6, 2, 4), top * CFrame.new(0, 1, 0), Color3.new(1, 1, 1))
		hit.Transparency = 1
		decor(hit)
		hit.Name = "Toppings"
		stationPrompt(hit, "Toppings", id)
		stations.Toppings = hit
	end
	-- Ice & sugar
	do
		local top = cabinet(10.5, -10, 6, 4)
		local bin = newPart(model, Vector3.new(2.6, 1.2, 2.4), top * CFrame.new(-1.3, 0.6, 0), Color3.fromRGB(225, 240, 250), Enum.Material.Glass)
		bin.Transparency = 0.3
		for k = 1, 5 do
			local cube = newPart(model, Vector3.new(0.6, 0.6, 0.6), top * CFrame.new(-2 + (k % 3) * 0.6, 1.1, -0.6 + (k % 2) * 0.9) * CFrame.Angles(k, k * 2, 0), Color3.fromRGB(240, 250, 255), Enum.Material.Glass)
			cube.Transparency = 0.25
			decor(cube)
		end
		for i, col in { "#F7E6CC", "#89634D", "#FFFFFF" } do
			vcyl(model, 1.4, 0.9, top * CFrame.new(0.8 + (i - 1) * 0.95, 0.7, 0.5), C(col), Enum.Material.Glass).Transparency = 0.15
		end
		bin.Name = "IceSugar"
		stationPrompt(bin, "IceSugar", id)
		stations.IceSugar = bin
	end
	-- Shaker & sealer machine (right side wall, facing the room)
	do
		local top = cabinet(13, -1.5, 4, 7, -math.pi / 2)
		newPart(model, Vector3.new(4, 0.8, 3), top * CFrame.new(-1.5, 0.4, 0), Color3.fromRGB(240, 240, 245), Enum.Material.SmoothPlastic)
		newPart(model, Vector3.new(0.8, 4.5, 0.8), top * CFrame.new(-1.5, 2.6, -1.1), Color3.fromRGB(240, 240, 245), Enum.Material.SmoothPlastic)
		local head = newPart(model, Vector3.new(2.4, 1, 2.4), top * CFrame.new(-1.5, 3.9, 0), accent)
		head.Name = "SealHead"
		local shaker = vcyl(model, 2.4, 1.3, top * CFrame.new(1.6, 1.2, 0), Color3.fromRGB(225, 225, 232), Enum.Material.Metal)
		ball(model, 1.3, top * CFrame.new(1.6, 2.4, 0), accent)
		local _ = shaker
		-- Recipe Lab corner (0.6.0): notebook + beaker + a label on the bench front (+Z faces the room).
		local book = newPart(model, Vector3.new(1.6, 0.18, 1.2), top * CFrame.new(0, 0.1, 2.5) * CFrame.Angles(0, 0.2, 0), C(Palette.Taro))
		decor(book)
		local pages = newPart(model, Vector3.new(1.45, 0.1, 1.05), top * CFrame.new(0, 0.22, 2.5) * CFrame.Angles(0, 0.2, 0), C(Palette.CreamLight))
		decor(pages)
		local beaker = vcyl(model, 0.9, 0.6, top * CFrame.new(1.2, 0.45, 2.7), Color3.fromRGB(190, 230, 214), Enum.Material.Glass)
		beaker.Transparency = 0.35
		decor(beaker)
		local labSign = newPart(model, Vector3.new(3.6, 0.9, 0.1), top * CFrame.new(0, -1.2, 3.58), C(Palette.CreamLight))
		decor(labSign)
		surfaceText(labSign, Enum.NormalId.Back, "🧪 Recipe Lab", C(Palette.Ink))
		local hit = newPart(model, Vector3.new(7, 4, 4), top * CFrame.new(0, 2, 0), Color3.new(1, 1, 1))
		hit.Transparency = 1
		decor(hit)
		hit.Name = "ShakeSeal"
		stationPrompt(hit, "ShakeSeal", id)
		stations.ShakeSeal = hit
	end
	-- Front counter
	do
		local cf = at(0, 0, 7)
		newPart(model, Vector3.new(18, 3.6, 2.6), cf * CFrame.new(0, 2.8, 0), wood, Enum.Material.Wood)
		local top = newPart(model, Vector3.new(18.6, 0.35, 3.2), cf * CFrame.new(0, 4.75, 0), cream, Enum.Material.Marble)
		R(newPart(model, Vector3.new(18.2, 1.2, 0.2), cf * CFrame.new(0, 2.4, 1.35), accent), "accent")
		local bell = ball(model, 0.7, cf * CFrame.new(5.5, 5.2, 0.6), C(Palette.Gold), Enum.Material.Metal)
		decor(bell)
		top.Name = "Counter"
		stationPrompt(top, "Counter", id)
		stations.Counter = top
		-- Cash register (cute block)
		newPart(model, Vector3.new(2, 1.4, 1.6), cf * CFrame.new(-5.5, 5.6, 0), C(Palette.Cream))
		newPart(model, Vector3.new(1.6, 0.8, 0.2), cf * CFrame.new(-5.5, 6.4, -0.6), C(Palette.Ink))
	end
	-- Plants inside
	for _, x in { -14, 14 } do
		vcyl(model, 1.6, 1.8, at(x, 1.8, 9), C(Palette.Strawberry))
		local leaves = ball(model, 2.6, at(x, 3.6, 9), C(Palette.Matcha), Enum.Material.Grass)
		decor(leaves)
	end

	-- Outdoor seating (customers sit here after being served)
	local seatCFs = {}
	for _, x in { -12, 12 } do
		local tcf = at(x, 0, 17)
		vcyl(model, 2.8, 0.5, tcf * CFrame.new(0, 1.4, 0), woodDark, Enum.Material.Wood)
		vcyl(model, 0.3, 4, tcf * CFrame.new(0, 2.9, 0), cream, Enum.Material.Wood)
		vcyl(model, 7, 0.25, tcf * CFrame.new(0, 3.5, 0), woodDark)
		local umbrella = R(vcyl(model, 0.6, 7.5, tcf * CFrame.new(0, 7, 0), accent), "accent")
		decor(umbrella)
		for _, dx in { -2.4, 2.4 } do
			newPart(model, Vector3.new(1.6, 0.4, 1.6), tcf * CFrame.new(dx, 1.8, 0), C(Palette.Cream))
			vcyl(model, 1.6, 0.4, tcf * CFrame.new(dx, 0.8, 0), woodDark)
			table.insert(seatCFs, tcf * CFrame.new(dx, 0, 0) * CFrame.Angles(0, if dx < 0 then -math.pi / 2 else math.pi / 2, 0))
		end
	end

	-- Garden patch (Phase 4: becomes the ingredient garden)
	do
		local g = at(-24, 0, -2)
		newPart(model, Vector3.new(10, 0.8, 18), g * CFrame.new(0, 0.4, 0), Color3.fromRGB(122, 94, 70), Enum.Material.Ground)
		for row = 0, 2 do
			for col = 0, 1 do
				local sprout = ball(model, 1.4, g * CFrame.new(-2.2 + col * 4.4, 1.3, -6 + row * 6), C(Palette.Matcha), Enum.Material.Grass)
				decor(sprout)
			end
		end
		local gsign = newPart(model, Vector3.new(5, 1.6, 0.3), g * CFrame.new(0, 2.6, 9.4), wood, Enum.Material.Wood)
		surfaceText(gsign, Enum.NormalId.Back, "Garden (soon!)", cream)
	end

	-- Cosmetic upgrades are prebuilt and parented in when owned.
	local cosmetics: { [string]: Instance } = {}
	do
		local lights = Instance.new("Model")
		lights.Name = "fairy_lights"
		local colors = { C(Palette.Gold), C(Palette.Strawberry), C(Palette.Cream), C(Palette.Taro) }
		for i = 0, 16 do
			local x = -16 + i * 2
			local sag = math.sin((i % 4) / 4 * math.pi) * 0.6
			local bulb = ball(lights, 0.55, at(x, 9.8 - sag, 14.4), colors[(i % #colors) + 1], Enum.Material.Neon)
			decor(bulb)
			if i % 4 == 0 then
				light(bulb, 8, 0.5, colors[(i % #colors) + 1])
			end
		end
		cosmetics.fairy_lights = lights
		local boxes = Instance.new("Model")
		boxes.Name = "flower_boxes"
		for _, x in { -16.8, 16.8 } do
			flowerBed(boxes, at(x, 3.6, -2) * CFrame.Angles(0, math.pi / 2, 0), 14)
		end
		cosmetics.flower_boxes = boxes

		-- Tier 2 "Neighborhood Boba Shop": wooden patio, two more tables, planters, lantern posts.
		local patio = Instance.new("Model")
		patio.Name = "tier2"
		R(newPart(patio, Vector3.new(44, 0.5, 12), at(0, 0.25, 18), Color3.fromRGB(214, 174, 138), Enum.Material.WoodPlanks), "floor")
		for _, x in { -21.5, 21.5 } do
			R(newPart(patio, Vector3.new(1, 2.2, 12), at(x, 1.1, 18), wood, Enum.Material.Wood), "trim")
			local planter = newPart(patio, Vector3.new(2.4, 1.6, 2.4), at(x, 1.3, 24.5), C(Palette.CreamLight), Enum.Material.Plaster)
			local _ = planter
			local bush = ball(patio, 3, at(x, 3, 24.5), C(Palette.Matcha), Enum.Material.Grass)
			decor(bush)
			vcyl(patio, 9, 0.5, at(x, 4.5, 12.5), woodDark, Enum.Material.Wood)
			local lamp = ball(patio, 1.4, at(x, 9.4, 12.5), C(Palette.Cream))
			decor(lamp)
			light(lamp, 14, 0.8)
		end
		for _, x in { -18, 18 } do
			local tcf = at(x, 0, 21)
			vcyl(patio, 2.8, 0.5, tcf * CFrame.new(0, 1.9, 0), woodDark, Enum.Material.Wood)
			vcyl(patio, 0.3, 3.6, tcf * CFrame.new(0, 3.4, 0), cream, Enum.Material.Wood)
			for _, dz in { -2.2, 2.2 } do
				newPart(patio, Vector3.new(1.6, 0.4, 1.6), tcf * CFrame.new(0, 2.3, dz), C(Palette.Cream))
			end
		end
		local star = R(newPart(patio, Vector3.new(4.5, 1.4, 0.3), at(0, 17.4, 10.6), accent), "accent")
		surfaceText(star, Enum.NormalId.Back, "★ Tier 2 ★", C(Palette.Ink))
		decor(star)
		cosmetics.tier2 = patio

		-- Tier 3 "Boba Café": a pickup window at the right end of the counter (the Junior Barista
		-- hands drinks over here), a striped awning and a café sign above the tier-2 star.
		local cafe = Instance.new("Model")
		cafe.Name = "tier3"
		local mat = newPart(cafe, Vector3.new(4, 0.12, 3), at(5.5, 0.06, 10.2), C(Palette.CreamLight), Enum.Material.Fabric)
		decor(mat)
		local pick = R(newPart(cafe, Vector3.new(4.4, 1.1, 0.25), at(5.5, 8.7, 8.4), accent), "accent")
		surfaceText(pick, Enum.NormalId.Back, "🧋 Pickup", C(Palette.Ink))
		decor(pick)
		for _, x in { 3.4, 7.6 } do
			vcyl(cafe, 3.6, 0.25, at(x, 6.9, 8.4), woodDark, Enum.Material.Wood)
		end
		for i = 0, 5 do
			local stripe = newPart(cafe, Vector3.new(0.9, 0.2, 2.6), at(3.25 + i * 0.9, 9.7, 9.4) * CFrame.Angles(math.rad(-18), 0, 0), if i % 2 == 0 then accent else cream)
			decor(stripe)
		end
		local cafeSign = R(newPart(cafe, Vector3.new(8, 1.6, 0.3), at(0, 19.4, 10.6), C(Palette.CreamLight)), "trim")
		surfaceText(cafeSign, Enum.NormalId.Back, "☕ Boba Café ☕", C(Palette.Ink))
		decor(cafeSign)
		cosmetics.tier3 = cafe
	end

	local tier2Seats = {}
	for _, x in { -18, 18 } do
		for _, dz in { -2.2, 2.2 } do
			table.insert(tier2Seats, at(x, 0.5, 21 + dz) * CFrame.Angles(0, if dz < 0 then 0 else math.pi, 0))
		end
	end

	model.Parent = root
	return {
		id = id,
		model = model,
		origin = origin,
		owner = nil,
		stations = stations,
		queueCF = at(0, 0, 11.5), -- faces -Z: toward the counter
		approachCF = at(0, 0, 24),
		spawnCF = at(0, 3, -4) * CFrame.Angles(0, math.pi, 0), -- barista faces the counter (+Z)
		customerSpawnCF = at(if id % 2 == 0 then -14 else 14, 0, 40),
		seatCFs = seatCFs,
		baseSeatCount = #seatCFs,
		tier2Seats = tier2Seats,
		-- 0.7.0 staff: where the helped guest waits (faces -Z, the counter), and each role's post.
		pickupCF = at(5.5, 0, 10.2),
		staffPosts = {
			register = at(-3.4, 1, 4.8) * CFrame.Angles(0, math.pi, 0), -- beside the register (it would hide the cashier's face), facing the street (+Z)
			pickup = at(5.5, 1, 4.8) * CFrame.Angles(0, math.pi, 0), -- the pickup sign hangs above the barista's hat
			patio = at(-5, 0.5, 12.8) * CFrame.Angles(0, math.pi, 0), -- on the tier-2 deck
		},
		sign = sign,
		menu = menu,
		menuList = menuList,
		cosmetics = cosmetics,
		accent = accentHex,
	}
end

-- ---------------------------------------------------------------- public API
function WorldService.Init()
	buildLighting()
	local root = Instance.new("Folder")
	root.Name = "BobaWorld"
	root.Parent = workspace
	buildVillage(root)
	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = root
	for i, def in PLOT_POS do
		local origin = CFrame.new(def[1]) * CFrame.Angles(0, def[2], 0)
		plots[i] = buildShop(plotsFolder, i, origin, ACCENTS[i])
	end
	-- Remove any default spawn/baseplate left in the place file.
	local base = workspace:FindFirstChild("Baseplate")
	if base then
		base:Destroy()
	end
	for _, d in workspace:GetChildren() do
		if d:IsA("SpawnLocation") then
			d:Destroy()
		end
	end
	-- Where characters appear before their save loads (then they're moved into their shop).
	-- On the plaza's south edge facing the fountain; invisible, no force field.
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "VillageSpawn"
	spawn.Size = Vector3.new(6, 0.2, 6)
	spawn.CFrame = CFrame.new(0, 0.2, 36)
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.Transparency = 1
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = root
end

function WorldService.Start() end

function WorldService.claim(player: Player): Plot?
	if byPlayer[player] then
		return byPlayer[player]
	end
	for _, plot in plots do
		if plot.owner == nil then
			plot.owner = player
			byPlayer[player] = plot
			plot.model:SetAttribute("OwnerUserId", player.UserId)
			plot.sign.Text = player.DisplayName .. "'s Boba"
			return plot
		end
	end
	return nil
end

function WorldService.release(player: Player)
	local plot = byPlayer[player]
	if not plot then
		return
	end
	byPlayer[player] = nil
	plot.owner = nil
	plot.model:SetAttribute("OwnerUserId", 0)
	plot.sign.Text = "Open Boba Shop"
	plot.model:SetAttribute("CafeName", nil)
	WorldService.buildFurniture(plot, {}, 1)
	WorldService.setMenu(plot, {})
	WorldService.applyCosmetics(plot, {}, 1, Themes.Default)
end

-- Rebuilds the shop's placed furniture (cheap: ≤ 40 pieces of ≤ 8 parts). Returns the folder.
function WorldService.buildFurniture(plot: Plot, placed: { any }, tier: number): Folder
	local folder = plot.model:FindFirstChild("Furniture")
	if folder then
		folder:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "Furniture"
	local accent = C(plot.accent)
	for i, p in placed do
		local item = Furniture.ById[p.id]
		if item then
			local zone = FurnitureLogic.zoneFor(CafeLayout, FurnitureLogic.rect(Furniture, item, p))
			local y = if zone then FurnitureLogic.floorY(CafeLayout, zone, p.x, p.z, tier) else 0
			local m = FurnitureBuilder.build(p.id, FurnitureBuilder.placeCF(plot.origin, p.x, y, p.z, p.r), accent)
			m:SetAttribute("Index", i)
			m.Parent = f
		end
	end
	f.Parent = plot.model
	;(plot :: any).furniturePlaced = placed
	;(plot :: any).furnitureTier = tier
	if WorldService.onFurnitureBuilt then
		WorldService.onFurnitureBuilt(f)
	end
	return f
end
WorldService.onFurnitureBuilt = nil :: ((Folder) -> ())?

function WorldService.get(player: Player): Plot?
	return byPlayer[player]
end

-- Shows owned cosmetic upgrades, the tier-2 patio, and recolors the shop with its theme.
function WorldService.applyCosmetics(plot: Plot, upgrades: { [string]: boolean }, tier: number?, themeId: string?, finish: { [string]: string }?)
	for id, inst in plot.cosmetics do
		local show = if id == "tier2" then (tier or 1) >= 2 elseif id == "tier3" then (tier or 1) >= 3 else upgrades[id] == true
		inst.Parent = if show then plot.model else nil
	end
	-- Seats: the patio adds four more.
	while #plot.seatCFs > plot.baseSeatCount do
		table.remove(plot.seatCFs)
	end
	if (tier or 1) >= 2 then
		for _, cf in plot.tier2Seats do
			table.insert(plot.seatCFs, cf)
		end
	end
	-- The tier-2 deck raises the yard floor: lift yard furniture onto it.
	local pf = (plot :: any).furniturePlaced
	if pf and #pf > 0 and (plot :: any).furnitureTier ~= (tier or 1) then
		WorldService.buildFurniture(plot, pf, tier or 1)
	end
	local theme = Themes.ById[themeId or Themes.Default] or Themes.ById[Themes.Default]
	local colors = theme.colors :: any
	local accentHex = colors.accent or plot.accent
	-- Floor / wall / outside finishes picked in Decorate override the theme for those roles only.
	-- "accent" also repaints the second awning stripe a lighter tone so the stripes stay visible.
	local over: { [string]: any } = {}
	for _, kind in { "floor", "wall", "accent", "roof" } do
		local opt = finish and Furniture.FinishById[kind][finish[kind] or "theme"]
		if opt and opt.color then
			over[kind] = opt
		end
	end
	local function paint(container: Instance)
		for _, d in container:GetDescendants() do
			local role = d:GetAttribute("ThemeRole")
			if role and d:IsA("BasePart") then
				if d:GetAttribute("BaseMaterial") == nil then
					d:SetAttribute("BaseMaterial", d.Material.Name)
				end
				local o = over[role]
				d.Color = C(if o then o.color else if role == "accent" then accentHex else colors[role])
				d.Material = if o and o.material then FurnitureBuilder.Materials[o.material] else (Enum.Material :: any)[d:GetAttribute("BaseMaterial")]
			end
		end
	end
	paint(plot.model)
	for _, inst in plot.cosmetics do
		if inst.Parent == nil then
			paint(inst) -- keep hidden cosmetics in sync so they match when shown
		end
	end
end

-- Chalkboard rows: lid-colour dot, recipe name, ingredient icons. Rows shrink to fit.
WorldService.MenuMaxCells = 16
function WorldService.setMenu(plot: Plot, recipeIds: { string }, special: string?)
	local list = plot.menuList
	list:ClearAllChildren()
	-- The board shows at most 16 cells: today's special first (starred), then the newest drinks.
	-- Anything else is summed up in a "+N more" cell that points at the Recipe Book.
	local shown: { string } = {}
	if special and table.find(recipeIds, special) then
		table.insert(shown, special)
	end
	local more = 0
	local room = WorldService.MenuMaxCells - #shown
	local rest = {}
	for _, id in recipeIds do
		if id ~= special then
			table.insert(rest, id)
		end
	end
	if #rest > room then
		room -= 1 -- keep a cell for the "+N more" note
		more = #rest - room
	end
	for i = math.max(1, #rest - room + 1), #rest do
		table.insert(shown, rest[i])
	end
	local cells = #shown + (if more > 0 then 1 else 0)
	-- One column up to 6 drinks, then two columns; rows shrink to fit the 156px under the title.
	local cols = if cells > 6 then 2 else 1
	local perCol = math.max(1, math.ceil(cells / cols))
	local rowH = math.clamp(math.floor(160 / perCol) - 4, 16, 38)
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(1 / cols, if cols > 1 then -8 else 0, 0, rowH)
	grid.CellPadding = UDim2.fromOffset(if cols > 1 then 16 else 0, 4)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.FillDirection = Enum.FillDirection.Vertical
	grid.FillDirectionMaxCells = perCol
	grid.Parent = list
	if more > 0 then
		local note = Instance.new("TextLabel")
		note.Name = "More"
		note.LayoutOrder = 999
		note.BackgroundTransparency = 1
		note.Font = Enum.Font.FredokaOne
		note.TextScaled = true
		note.TextXAlignment = Enum.TextXAlignment.Left
		note.TextColor3 = C(Palette.Gold)
		note.Text = "+" .. more .. " more in your Recipe Book 📖"
		note.Parent = list
	end
	recipeIds = shown
	for i, id in recipeIds do
		local r = Recipes.ById[id]
		if r then
			local row = Instance.new("Frame")
			row.Name = id
			row.BackgroundTransparency = 1
			row.LayoutOrder = i
			local dot = Instance.new("Frame")
			dot.AnchorPoint = Vector2.new(0, 0.5)
			dot.Position = UDim2.fromScale(0, 0.5)
			dot.Size = UDim2.fromOffset(rowH - 12, rowH - 12)
			dot.BackgroundColor3 = C(r.lid)
			Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
			local st = Instance.new("UIStroke", dot)
			st.Color = C(Palette.CreamLight)
			st.Thickness = 2
			dot.Parent = row
			local name = Instance.new("TextLabel")
			name.BackgroundTransparency = 1
			name.Position = UDim2.fromOffset(rowH, 0)
			name.Size = UDim2.new(0.62, -rowH, 1, 0)
			name.Font = Enum.Font.FredokaOne
			name.TextScaled = true
			name.TextXAlignment = Enum.TextXAlignment.Left
			name.TextColor3 = C(Palette.CreamLight)
			name.Text = if id == special then "⭐ " .. r.name else r.name
			if id == special then
				name.TextColor3 = C(Palette.Gold)
			end
			name.Parent = row
			local icons = {}
			if r.tea then
				table.insert(icons, Ingredients.ById[r.tea].icon)
			end
			for _, a in r.addins do
				table.insert(icons, Ingredients.ById[a].icon)
			end
			for _, t in r.toppings do
				table.insert(icons, Ingredients.ById[t].icon)
			end
			local ic = Instance.new("TextLabel")
			ic.BackgroundTransparency = 1
			ic.AnchorPoint = Vector2.new(1, 0)
			ic.Position = UDim2.fromScale(1, 0)
			ic.Size = UDim2.new(0.38, -6, 1, 0)
			ic.Font = Enum.Font.GothamMedium
			ic.TextScaled = true
			ic.TextXAlignment = Enum.TextXAlignment.Right
			ic.TextColor3 = C(Palette.CreamLight)
			ic.Text = table.concat(icons, " ")
			ic.Parent = row
			row.Parent = list
		end
	end
end

-- Is the player's character close enough to their own station to use it?
function WorldService.nearStation(player: Player, station: string, maxDist: number): boolean
	local plot = byPlayer[player]
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not plot or not hrp then
		return false
	end
	local part = plot.stations[station]
	if not part then
		return false
	end
	local offset = hrp.Position - part.Position
	return Vector3.new(offset.X, 0, offset.Z).Magnitude <= maxDist
end

-- Is the player standing in (or right in front of) their own café? Plot-local box, generous margins.
function WorldService.inOwnShop(player: Player): boolean
	local plot = byPlayer[player]
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not plot or not hrp then
		return false
	end
	local p = plot.origin:PointToObjectSpace(hrp.Position)
	return p.X >= -32 and p.X <= 32 and p.Z >= -18 and p.Z <= 34
end

function WorldService.all(): { Plot }
	return plots
end

local _ = Players
return WorldService
