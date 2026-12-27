--!strict
-- Charming NPC customers built from parts (no Humanoid: cheap, no pathfinding failures).
-- One customer per shop at a time in the vertical slice; queue support is a Phase 2 item.
-- Flow: spawn -> walk to counter -> order bubble -> (served) react -> sit -> leave.

local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Customers = require(Shared.Config.Customers)
local JournalConfig = require(Shared.Config.Journal)
local Journal = require(Shared.Logic.Journal)
local Recipes = require(Shared.Config.Recipes)
local Ingredients = require(Shared.Config.Ingredients)
local Economy = require(Shared.Config.Economy)
local Palette = require(Shared.Config.Palette)
local CupBuilder = require(Shared.CupBuilder)
local Util = require(Shared.Util)
local C = Util.color

local CustomerService = {}
-- Staff (EmployeeService) listens here. ordered(player, npc): a guest at the counter just ordered.
-- sipDone(player, seatCF): a seated guest finished their drink and is about to leave.
CustomerService.remarkFor = nil :: ((Player) -> string?)?
CustomerService.cupDesignFor = nil :: ((Player) -> any?)?
CustomerService.listeners = { ordered = {}, sipDone = {} } :: { ordered: { (Player, any) -> () }, sipDone: { (Player, CFrame) -> () } }

local FACES = {
	idle = "• ᴗ •",
	waiting = "• ‿ •",
	thinking = "• _ •",
	happy = "^ ᴗ ^",
	starry = "★ ᴗ ★",
	sleepy = "- ᴗ -",
	sip = "˘ ᴗ ˘", -- eyes closed, enjoying a sip
}
local WALK_SPEED = 9
local HIP = 2.1

type Npc = {
	def: any,
	model: Model,
	root: BasePart,
	bodyWeld: Weld,
	face: TextLabel,
	bubble: BillboardGui,
	speech: TextLabel,
	speechGui: BillboardGui,
	rightArm: BasePart,
	state: string,
	orderId: number?,
	spawnedAt: number,
	token: number,
}

type ShopCtx = {
	player: Player,
	plot: any,
	line: { Npc }, -- customers waiting, front (index 1) is at the counter
	all: { [Npc]: boolean }, -- every live NPC for this shop (incl. seated/leaving)
	seats: { [number]: Npc },
	running: boolean,
	capacity: number,
	patienceBonus: number,
}

local shops: { [Player]: ShopCtx } = {}
local rng = Random.new()
local hooks: { onArrive: ((Player, any) -> any)?, onLeave: ((Player) -> ())? } = {}

local function pick<T>(list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

-- ------------------------------------------------------------------ building
local function weldPart(model: Model, root: BasePart, weldTo: BasePart, size: Vector3, offset: CFrame, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	if shape then
		p.Shape = shape
	end
	p.CFrame = weldTo.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = weldTo
	w.Part1 = p
	w.Parent = p
	p.Parent = model
	local _ = root
	return p
end

local function buildNpc(def: any, cf: CFrame): Npc
	local model = Instance.new("Model")
	model.Name = "Customer_" .. def.id
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CFrame = cf * CFrame.new(0, HIP, 0)
	root.Parent = model
	model.PrimaryPart = root

	-- Legs stay on the root; the upper body hangs off a Weld we can bob while walking.
	local pants = C(Palette.BrownSugar)
	weldPart(model, root, root, Vector3.new(0.9, 1.9, 0.9), CFrame.new(-0.5, -1.1, 0), pants)
	weldPart(model, root, root, Vector3.new(0.9, 1.9, 0.9), CFrame.new(0.5, -1.1, 0), pants)

	local torso = Instance.new("Part")
	torso.Name = "Torso"
	torso.Size = Vector3.new(2.1, 2, 1.2)
	torso.Color = C(def.shirt)
	torso.Material = Enum.Material.SmoothPlastic
	torso.CanCollide = false
	torso.CanQuery = false
	torso.Massless = true
	torso.CFrame = root.CFrame * CFrame.new(0, 1, 0)
	local bodyWeld = Instance.new("Weld")
	bodyWeld.Part0 = root
	bodyWeld.Part1 = torso
	bodyWeld.C0 = CFrame.new(0, 1, 0)
	bodyWeld.Parent = torso
	torso.Parent = model

	local skin = C(def.skin)
	local leftArm = weldPart(model, root, torso, Vector3.new(0.7, 1.8, 0.7), CFrame.new(-1.45, -0.05, 0), skin)
	local rightArm = weldPart(model, root, torso, Vector3.new(0.7, 1.8, 0.7), CFrame.new(1.45, -0.05, 0), skin)
	leftArm.Name = "LeftArm"
	rightArm.Name = "RightArm"
	local head = weldPart(model, root, torso, Vector3.new(2.1, 2, 2), CFrame.new(0, 2.05, 0), skin)
	head.Name = "Head"
	local hair = C(def.hair)
	weldPart(model, root, head, Vector3.new(2.25, 0.6, 2.2), CFrame.new(0, 1.1, 0), hair)
	weldPart(model, root, head, Vector3.new(2.25, 1.6, 0.4), CFrame.new(0, 0.3, 1.05), hair)
	-- Rosy cheeks
	for _, x in { -0.65, 0.65 } do
		local cheek = weldPart(model, root, head, Vector3.new(0.4, 0.25, 0.05), CFrame.new(x, -0.35, -1.01), C(Palette.Strawberry))
		cheek.Transparency = 0.2
	end
	if def.accessory == "glasses" then
		weldPart(model, root, head, Vector3.new(1.7, 0.12, 0.06), CFrame.new(0, 0.2, -1.04), C(Palette.Ink))
	elseif def.accessory == "beret" then
		weldPart(model, root, head, Vector3.new(0.4, 2.4, 2.4), CFrame.new(0.2, 1.45, 0) * CFrame.Angles(0, 0, math.pi / 2 + 0.15), C(Palette.Matcha), Enum.PartType.Cylinder)
	elseif def.accessory == "hat" then
		weldPart(model, root, head, Vector3.new(0.25, 3, 3), CFrame.new(0, 1.45, 0) * CFrame.Angles(0, 0, math.pi / 2), C(Palette.Cream), Enum.PartType.Cylinder)
		weldPart(model, root, head, Vector3.new(0.9, 2, 2), CFrame.new(0, 1.9, 0) * CFrame.Angles(0, 0, math.pi / 2), C(Palette.Cream), Enum.PartType.Cylinder)
	elseif def.accessory == "bow" then
		weldPart(model, root, head, Vector3.new(0.5, 0.5, 0.3), CFrame.new(0.7, 1.35, 0), C(Palette.Strawberry), Enum.PartType.Ball)
		weldPart(model, root, head, Vector3.new(0.5, 0.5, 0.3), CFrame.new(1.2, 1.35, 0), C(Palette.Strawberry), Enum.PartType.Ball)
	elseif def.accessory == "cap" then
		-- Barista cap: a crown in the shirt colour with a short brim pointing forward (-Z is the face).
		weldPart(model, root, head, Vector3.new(2.3, 0.7, 2.3), CFrame.new(0, 1.3, 0), C(def.shirt))
		weldPart(model, root, head, Vector3.new(2.1, 0.15, 1.1), CFrame.new(0, 1.0, -1.5), C(def.shirt))
	elseif def.accessory == "crown" then
		-- VIP: a little gold crown.
		weldPart(model, root, head, Vector3.new(1.8, 0.5, 1.8), CFrame.new(0, 1.55, 0), C(Palette.Gold))
		for _, x in { -0.65, 0, 0.65 } do
			weldPart(model, root, head, Vector3.new(0.35, 0.35, 0.35), CFrame.new(x, 1.95, -0.6), C(Palette.Gold), Enum.PartType.Ball)
		end
	elseif def.accessory == "headphones" then
		weldPart(model, root, head, Vector3.new(2.5, 0.25, 0.4), CFrame.new(0, 1.15, 0), C(Palette.Taro))
		for _, x in { -1.15, 1.15 } do
			weldPart(model, root, head, Vector3.new(0.45, 0.9, 0.9), CFrame.new(x, 0.2, 0), C(Palette.Taro))
		end
	end

	-- Face
	local faceGui = Instance.new("SurfaceGui")
	faceGui.Face = Enum.NormalId.Front
	faceGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	faceGui.PixelsPerStud = 50
	faceGui.LightInfluence = 0.5
	local face = Instance.new("TextLabel")
	face.BackgroundTransparency = 1
	face.Size = UDim2.fromScale(1, 0.55)
	face.Position = UDim2.fromScale(0, 0.3)
	face.Font = Enum.Font.GothamBold
	face.TextScaled = true
	face.TextColor3 = C(Palette.Ink)
	face.Text = FACES.idle
	face.Parent = faceGui
	faceGui.Parent = head

	-- Order bubble (filled in on arrival)
	local bubble = Instance.new("BillboardGui")
	bubble.Name = "OrderBubble"
	-- Compact card just above the head, drawn on top so shop signs/roofs never cut it off
	-- (playtest: the old 250x128 card at +6.6 studs hid behind the shop sign).
	bubble.Size = UDim2.fromOffset(220, 76)
	bubble.StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0)
	bubble.AlwaysOnTop = true
	bubble.MaxDistance = 55
	bubble.Enabled = false
	bubble.Adornee = head
	bubble.Parent = model

	local speechGui = Instance.new("BillboardGui")
	speechGui.Name = "Speech"
	speechGui.Size = UDim2.fromOffset(240, 60)
	speechGui.StudsOffsetWorldSpace = Vector3.new(0, 3.6, 0)
	speechGui.MaxDistance = 60
	speechGui.Enabled = false
	speechGui.Adornee = head
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = C(Palette.CreamLight)
	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 14)
	local stroke = Instance.new("UIStroke", frame)
	stroke.Color = C(Palette.BrownSugar)
	stroke.Thickness = 2
	local speech = Instance.new("TextLabel")
	speech.BackgroundTransparency = 1
	speech.Size = UDim2.new(1, -16, 1, -10)
	speech.Position = UDim2.fromOffset(8, 5)
	speech.Font = Enum.Font.GothamMedium
	speech.TextScaled = true
	speech.TextWrapped = true
	speech.TextColor3 = C(Palette.Ink)
	speech.Parent = frame
	frame.Parent = speechGui
	speechGui.Parent = model

	model.Parent = workspace:WaitForChild("BobaWorld")
	return {
		def = def,
		model = model,
		root = root,
		bodyWeld = bodyWeld,
		face = face,
		bubble = bubble,
		speech = speech,
		speechGui = speechGui,
		rightArm = rightArm,
		state = "walking",
		orderId = nil,
		spawnedAt = os.clock(),
		token = 0,
	}
end

local function fillBubble(npc: Npc, order: any)
	local bubble = npc.bubble
	bubble:ClearAllChildren()
	local recipe = Recipes.ById[order.recipeId]
	local frame = Instance.new("Frame")
	frame.Name = "Card"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = C(Palette.CreamLight)
	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 18)
	local stroke = Instance.new("UIStroke", frame)
	stroke.Color = if order.vip then Color3.fromRGB(242, 193, 78) else C(Palette.BrownSugar)
	stroke.Thickness = if order.vip then 4 else 2
	-- Drink "icon": a round badge in the recipe's lid colour.
	local badge = Instance.new("TextLabel")
	badge.Name = "Cup"
	badge.AnchorPoint = Vector2.new(0, 0.5)
	badge.Position = UDim2.new(0, 8, 0.5, 0)
	badge.Size = UDim2.fromOffset(58, 58)
	badge.BackgroundColor3 = C(recipe.lid)
	badge.Font = Enum.Font.FredokaOne
	badge.TextScaled = true
	badge.Text = "🧋"
	Instance.new("UICorner", badge).CornerRadius = UDim.new(1, 0)
	local bs = Instance.new("UIStroke", badge)
	bs.Color = C(Palette.CreamLight)
	bs.Thickness = 3
	badge.Parent = frame
	local function text(name: string, t: string, y: number, h: number, font: Enum.Font, color: string)
		local l = Instance.new("TextLabel")
		l.Name = name
		l.BackgroundTransparency = 1
		l.Position = UDim2.fromOffset(74, y)
		l.Size = UDim2.new(1, -82, 0, h)
		l.Font = font
		l.TextScaled = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextColor3 = C(color)
		l.Text = t
		l.Parent = frame
	end
	local icons = {}
	if recipe.tea then
		table.insert(icons, Ingredients.ById[recipe.tea].icon)
	end
	for _, id in recipe.addins do
		table.insert(icons, Ingredients.ById[id].icon)
	end
	for _, id in recipe.toppings do
		table.insert(icons, Ingredients.ById[id].icon)
	end
	text("DrinkName", recipe.name .. (if order.cup == "cup_large" then " (L)" else ""), 9, 30, Enum.Font.FredokaOne, Palette.Ink)
	text("Icons", table.concat(icons, "  "), 42, 24, Enum.Font.GothamMedium, Palette.Ink)
	-- Little tail pointing at the customer's head.
	local tail = Instance.new("Frame")
	tail.AnchorPoint = Vector2.new(0.5, 0.5)
	tail.Position = UDim2.new(0.5, 0, 1, 0)
	tail.Size = UDim2.fromOffset(14, 14)
	tail.Rotation = 45
	tail.BackgroundColor3 = C(Palette.CreamLight)
	tail.BorderSizePixel = 0
	tail.ZIndex = 0
	tail.Parent = frame
	frame.Parent = bubble
	bubble:SetAttribute("Wanted", true)
	bubble.Enabled = true
end

-- ------------------------------------------------------------------ motion
-- Happy customer: little hearts float up and fade (more for better drinks).
local function hearts(npc: Npc, count: number)
	local head = npc.model:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	for i = 1, count do
		task.delay((i - 1) * 0.18, function()
			if not npc.model.Parent then
				return
			end
			local g = Instance.new("BillboardGui")
			g.Name = "Heart"
			g.Size = UDim2.fromOffset(36, 36)
			g.Adornee = head
			g.MaxDistance = 60
			local side = (rng:NextNumber() - 0.5) * 2.4
			g.StudsOffsetWorldSpace = Vector3.new(side, 1.6, 0)
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency = 1
			l.Size = UDim2.fromScale(1, 1)
			l.TextScaled = true
			l.Font = Enum.Font.FredokaOne
			l.Text = if i % 2 == 0 then "💕" else "💖"
			l.Parent = g
			g.Parent = npc.model
			local info = TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(g, info, { StudsOffsetWorldSpace = Vector3.new(side * 1.3, 4.4, 0) }):Play()
			TweenService:Create(l, info, { TextTransparency = 1 }):Play()
			task.delay(1.5, function()
				g:Destroy()
			end)
		end)
	end
end
CustomerService._hearts = hearts

local function say(npc: Npc, text: string, seconds: number?)
	npc.speech.Text = text
	npc.speechGui.Enabled = true
	-- Speech and the order card share the space above the head: the card waits.
	npc.bubble.Enabled = false
	npc.token += 1
	local token = npc.token
	task.delay(seconds or 4, function()
		if npc.token == token and npc.speechGui.Parent then
			npc.speechGui.Enabled = false
			if npc.bubble:GetAttribute("Wanted") then
				npc.bubble.Enabled = true
			end
		end
	end)
end

local function walkTo(npc: Npc, target: CFrame): boolean
	local flat = Vector3.new(target.Position.X, npc.root.Position.Y, target.Position.Z)
	if (flat - npc.root.Position).Magnitude < 0.05 then
		return npc.model.Parent ~= nil -- already there (lookAt with identical points is NaN)
	end
	local goal = CFrame.lookAt(npc.root.Position, flat)
	npc.root.CFrame = goal
	local dest = goal - goal.Position + target.Position + Vector3.new(0, HIP, 0)
	local dist = (dest.Position - npc.root.Position).Magnitude
	if dist < 0.05 then
		return true
	end
	local bob = TweenService:Create(npc.bodyWeld, TweenInfo.new(0.18, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { C0 = CFrame.new(0, 1.25, 0) * CFrame.Angles(0, 0, 0.04) })
	bob:Play()
	local tween = TweenService:Create(npc.root, TweenInfo.new(dist / WALK_SPEED, Enum.EasingStyle.Linear), { CFrame = dest })
	tween:Play()
	tween.Completed:Wait()
	bob:Cancel()
	npc.bodyWeld.C0 = CFrame.new(0, 1, 0)
	return npc.model.Parent ~= nil
end

local function face(npc: Npc, look: CFrame)
	local p = npc.root.Position
	local dir = look.LookVector
	TweenService:Create(npc.root, TweenInfo.new(0.25), { CFrame = CFrame.lookAt(p, p + Vector3.new(dir.X, 0, dir.Z)) }):Play()
end

local function hop(npc: Npc)
	local up = TweenService:Create(npc.bodyWeld, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 1, true), { C0 = CFrame.new(0, 1.8, 0) })
	up:Play()
end

-- ------------------------------------------------------------------ lifecycle
local QUEUE_SPACING = 4.5

local function slotCF(ctx: ShopCtx, idx: number): CFrame
	-- queueCF faces the counter (-Z), so +Z in its space is further back in line.
	return ctx.plot.queueCF * CFrame.new(0, 0, (idx - 1) * QUEUE_SPACING)
end

local function removeFromLine(ctx: ShopCtx, npc: Npc)
	local i = table.find(ctx.line, npc)
	if i then
		table.remove(ctx.line, i)
	end
end

local function despawn(ctx: ShopCtx, npc: Npc)
	removeFromLine(ctx, npc)
	for i, who in ctx.seats do
		if who == npc then
			ctx.seats[i] = nil
		end
	end
	ctx.all[npc] = nil
	npc.model:Destroy()
end

local function leave(ctx: ShopCtx, npc: Npc)
	npc.state = "leaving"
	removeFromLine(ctx, npc)
	npc.bubble.Enabled = false
	npc.bubble:SetAttribute("Wanted", false)
	walkTo(npc, ctx.plot.approachCF)
	walkTo(npc, ctx.plot.customerSpawnCF)
	if ctx.all[npc] then
		despawn(ctx, npc)
	end
end

-- Player level for guest picking (the rare VIP needs Lv4). OrderService sets this; 1 by default.
CustomerService.levelFor = nil :: ((Player) -> number)?

local function pickDef(ctx: ShopCtx): any
	local present = {}
	for npc in ctx.all do
		present[npc.def.id] = true
	end
	local level = if CustomerService.levelFor then CustomerService.levelFor(ctx.player) else 1
	return Journal.pick(Customers, JournalConfig, present, level, function()
		return math.random()
	end)
end

local function runCustomer(ctx: ShopCtx)
	local def = pickDef(ctx)
	local npc = buildNpc(def, ctx.plot.customerSpawnCF)
	ctx.all[npc] = true
	table.insert(ctx.line, npc)
	if not walkTo(npc, ctx.plot.approachCF) then
		return
	end
	-- Shuffle forward in line until we reach the counter.
	while ctx.running and ctx.all[npc] do
		local idx = table.find(ctx.line, npc)
		if not idx then
			return
		end
		if not walkTo(npc, slotCF(ctx, idx)) then
			return
		end
		if not table.find(ctx.line, npc) then
			return -- a Junior Barista took this guest to the pickup window mid-step
		end
		face(npc, ctx.plot.queueCF)
		if idx == 1 then
			break
		end
		if npc.state ~= "queued" then
			npc.state = "queued"
			npc.face.Text = FACES.idle
			say(npc, "Ooh, this place is popular!", 3)
		end
		task.wait(0.5)
	end
	if not ctx.running or not ctx.all[npc] then
		return
	end
	npc.state = "ordering"
	npc.face.Text = FACES.waiting
	local order = hooks.onArrive and hooks.onArrive(ctx.player, def)
	if not order then
		leave(ctx, npc)
		return
	end
	npc.orderId = order.id
	fillBubble(npc, order)
	say(npc, order.greet or pick(def.greetings), 3)
	hop(npc)
	for _, fn in CustomerService.listeners.ordered do
		task.spawn(fn, ctx.player, npc)
	end

	-- Gentle patience: leave politely, no penalty. Infinite during the tutorial.
	local patience = if order.tutorial then Economy.TutorialPatience else Economy.CustomerPatience + (ctx.patienceBonus or 0)
	local started = os.clock()
	while ctx.line[1] == npc and npc.state == "ordering" do
		task.wait(1)
		local waited = os.clock() - started
		if waited > patience * 0.6 and npc.face.Text == FACES.waiting then
			npc.face.Text = FACES.sleepy
		end
		if waited > patience then
			say(npc, "No worries, I'll come back another time!", 4)
			removeFromLine(ctx, npc)
			if hooks.onLeave then
				hooks.onLeave(ctx.player)
			end
			leave(ctx, npc)
			return
		end
	end
end

local function loop(ctx: ShopCtx)
	task.wait(2)
	while ctx.running do
		if #ctx.line < ctx.capacity + (ctx.extraLine or 0) then
			task.spawn(runCustomer, ctx)
			local d = Economy.CustomerSpawnDelay
			task.wait(rng:NextNumber(d[1], d[2]) * (ctx.spawnMult or 1))
		else
			task.wait(1)
		end
	end
end

-- ------------------------------------------------------------------ public API
function CustomerService.Init() end
function CustomerService.Start() end

function CustomerService.setHooks(onArrive: (Player, any) -> any, onLeave: (Player) -> ())
	hooks.onArrive = onArrive
	hooks.onLeave = onLeave
end

function CustomerService.startFor(player: Player, plot: any, patienceBonus: number, capacity: number?)
	if shops[player] then
		return
	end
	local ctx: ShopCtx = {
		player = player,
		plot = plot,
		line = {},
		all = {},
		seats = {},
		running = true,
		capacity = capacity or 1,
		patienceBonus = patienceBonus,
	}
	shops[player] = ctx
	task.spawn(loop, ctx)
end

-- Café events (rush hour): faster arrivals and extra queue spots. (1, 0) = normal.
function CustomerService.setRush(player: Player, spawnMult: number, extraLine: number)
	local ctx = shops[player] :: any
	if ctx then
		ctx.spawnMult = spawnMult
		ctx.extraLine = extraLine
	end
end

function CustomerService.configure(player: Player, patienceBonus: number, capacity: number)
	local ctx = shops[player]
	if ctx then
		ctx.patienceBonus = patienceBonus
		ctx.capacity = capacity
	end
end

function CustomerService.stopFor(player: Player)
	local ctx = shops[player]
	if not ctx then
		return
	end
	ctx.running = false
	for npc in ctx.all do
		despawn(ctx, npc)
	end
	shops[player] = nil
end

local function front(player: Player): Npc?
	local ctx = shops[player]
	local npc = ctx and ctx.line[1]
	return if npc and npc.state == "ordering" then npc else nil
end

-- The customer definition of the guest ordering at the counter (journal / VIP bonus).
function CustomerService.frontDef(player: Player): any?
	local npc = front(player)
	return npc and npc.def
end

function CustomerService.isWaitingAtCounter(player: Player): boolean
	return front(player) ~= nil
end

function CustomerService.customerName(player: Player): string?
	local npc = front(player)
	return npc and npc.def.name
end

function CustomerService.lineLength(player: Player): number
	local ctx = shops[player]
	return ctx and #ctx.line or 0
end

-- Served guest (by the player or a Junior Barista): carry the cup, find a seat, sip, leave.
local function enjoy(ctx: ShopCtx, npc: Npc, snapshot: any, recipeId: string?, stars: number, perfect: boolean)
	npc.state = "served"
	removeFromLine(ctx, npc) -- the next customer can step up
	npc.bubble.Enabled = false
	npc.bubble:SetAttribute("Wanted", false)
	npc.face.Text = if perfect then FACES.starry else FACES.happy
	local line = pick(npc.def.happy)
	if stars == 1 then
		line = "Thank you! " .. line
	end
	say(npc, line, 4)
	hop(npc)
	hearts(npc, if perfect then 5 elseif stars >= 2 then 3 else 1)
	-- Carry the actual drink the player made.
	local cup = CupBuilder.build(snapshot, { recipeId = recipeId, anchored = false, design = CustomerService.cupDesignFor and CustomerService.cupDesignFor(ctx.player) })
	cup:ScaleTo(0.32)
	cup:PivotTo(npc.rightArm.CFrame * CFrame.new(0, -1.1, -0.45))
	local w = Instance.new("WeldConstraint")
	w.Part0 = npc.rightArm
	w.Part1 = cup.PrimaryPart
	w.Parent = cup
	cup.Parent = npc.model

	task.spawn(function()
		task.wait(1.6)
		if not ctx.all[npc] then
			return
		end
		-- Find a free seat; if the patio is full, take the drink to go.
		local free = {}
		for i = 1, #ctx.plot.seatCFs do
			if ctx.seats[i] == nil then
				table.insert(free, i)
			end
		end
		if #free == 0 then
			leave(ctx, npc)
			return
		end
		local seatIndex = free[rng:NextInteger(1, #free)]
		local seat = ctx.plot.seatCFs[seatIndex]
		ctx.seats[seatIndex] = npc
		walkTo(npc, ctx.plot.approachCF)
		walkTo(npc, seat)
		if not ctx.all[npc] then
			return
		end
		-- Sit: lower and face the table.
		TweenService:Create(npc.root, TweenInfo.new(0.3), { CFrame = seat * CFrame.new(0, HIP - 0.2, 0) }):Play()
		npc.face.Text = FACES.happy
		-- Enjoy the drink: a few sips (eyes close, tiny hop); a perfect cup earns a heart per sip.
		for _ = 1, rng:NextInteger(2, 3) do
			task.wait(rng:NextNumber(1.6, 2.6))
			if not ctx.all[npc] then
				break
			end
			npc.face.Text = FACES.sip
			hop(npc)
			if perfect then
				hearts(npc, 1)
			end
			task.wait(0.8)
			npc.face.Text = if perfect then FACES.starry else FACES.happy
		end
		-- 0.7.1: sometimes a word about the café's decor (Cozy rating).
		local remark = ctx.all[npc] and CustomerService.remarkFor and CustomerService.remarkFor(ctx.player)
		if remark then
			say(npc, remark, 3)
		end
		task.wait(rng:NextNumber(0.5, 1.5))
		if ctx.all[npc] then
			for _, fn in CustomerService.listeners.sipDone do
				task.spawn(fn, ctx.player, seat)
			end
		end
		ctx.seats[seatIndex] = nil
		if ctx.all[npc] then
			leave(ctx, npc)
		end
	end)
end


-- React to a serve result from OrderService.
function CustomerService.react(player: Player, result: any, snapshot: any)
	local ctx = shops[player]
	local npc = front(player)
	if not ctx or not npc then
		return
	end
	if not result.accepted then
		npc.face.Text = FACES.thinking
		say(npc, pick(npc.def.remake), 5)
		task.delay(2.5, function()
			if npc.state == "ordering" then
				npc.face.Text = FACES.waiting
			end
		end)
		return
	end
	enjoy(ctx, npc, snapshot, result.recipeId, result.evaluation.stars, result.evaluation.perfect)
end

-- ------------------------------------------------------------------ Junior Barista (0.7.0)
-- The guest second in line, if they are standing still at their spot (never one mid-step).
function CustomerService.helperCandidate(player: Player): any?
	local ctx = shops[player]
	local npc = ctx and ctx.line[2]
	if not npc or npc.state ~= "queued" then
		return nil
	end
	local spot = slotCF(ctx, 2).Position + Vector3.new(0, HIP, 0)
	if (npc.root.Position - spot).Magnitude > 0.6 then
		return nil
	end
	return npc
end

function CustomerService.isAlive(player: Player, npc: any): boolean
	local ctx = shops[player]
	return ctx ~= nil and ctx.all[npc] == true
end

-- Step out of line to the pickup window and show the helper's order. The line closes up behind.
function CustomerService.toPickup(player: Player, npc: any, order: any): boolean
	local ctx = shops[player]
	if not ctx or not ctx.all[npc] or not table.find(ctx.line, npc) or not ctx.plot.pickupCF then
		return false
	end
	npc.state = "pickup"
	npc.orderId = order.id
	removeFromLine(ctx, npc)
	task.spawn(function()
		walkTo(npc, ctx.plot.pickupCF)
		if ctx.all[npc] then
			face(npc, ctx.plot.pickupCF)
			fillBubble(npc, order)
			npc.face.Text = FACES.waiting
		end
	end)
	return true
end

-- The helper's drink is ready: same happy seat flow as a player serve (a fixed 2-star cup).
function CustomerService.handOff(player: Player, npc: any, snapshot: any, recipeId: string, stars: number): boolean
	local ctx = shops[player]
	if not ctx or not ctx.all[npc] or npc.state ~= "pickup" then
		return false
	end
	enjoy(ctx, npc, snapshot, recipeId, stars, false)
	return true
end

-- NPC helpers shared with EmployeeService (staff are built and animated like customers).
CustomerService.npc = { build = buildNpc, say = say, hop = hop, walkTo = walkTo, face = face, hearts = hearts }

-- Exposed for headless smoke tests only.
CustomerService._buildNpc = buildNpc
CustomerService._fillBubble = fillBubble

return CustomerService
