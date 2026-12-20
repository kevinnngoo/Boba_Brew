--!strict
-- Placement mode for café decorating. A see-through "ghost" of the piece follows the pointer
-- (mouse, or wherever you tap on a phone), snapped to the 2-stud grid; it glows green where the
-- piece is allowed and red where it is not (the same FurnitureLogic rules the server enforces).
-- With no piece in hand, tapping furniture in your shop picks it up to move, turn or store.
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Furniture = require(Shared.Config.Furniture)
local CafeLayout = require(Shared.Config.CafeLayout)
local FurnitureLogic = require(Shared.Logic.FurnitureLogic)
local FurnitureBuilder = require(Shared.FurnitureBuilder)

local Theme = require(script.Parent.Theme)
local Store = require(script.Parent.Store)
local AudioController = require(script.Parent.AudioController)
local HUD = require(script.Parent.HUD)

local DecorMode = {}
DecorMode.active = false
DecorMode.holding = nil :: string? -- item id in hand
DecorMode.moving = nil :: number? -- index of the placed piece being moved
DecorMode.x, DecorMode.z, DecorMode.r = 0, 0, 0
DecorMode.valid = false
DecorMode.reason = nil :: string?

local root: Frame
local bar: Frame
local hint: TextLabel
local placeBtn: TextButton
local rotateBtn: TextButton
local storeBtn: TextButton
local ghost: Model? = nil
local highlight: Highlight? = nil
local toastFn: (string, string?) -> () = function() end
local conns: { RBXScriptConnection } = {}
local onExit: (() -> ())? = nil

DecorMode.Errors = {
	path = "Keep the customer path clear!",
	blocked = "That spot is saved for seats and doors.",
	zone = "Decorate your front yard or the window corner inside.",
	overlap = "Something is already there.",
	none_in_storage = "None left in storage — buy another in Decorate.",
	cafe_full = "Your café is full! Store something first.",
	locked = "Reach a higher shop level to unlock this.",
	not_enough_coins = "Not enough coins yet. Serve a few more drinks!",
	max_owned = "You own the most of this piece you can have.",
	slow_down = "Whoa, slow down a little!",
	network = "Couldn't reach the server — try again.",
}

local function plotModel(): Model?
	local s = Store.state
	local world = workspace:FindFirstChild("BobaWorld")
	local plots = world and world:FindFirstChild("Plots")
	return plots and s and plots:FindFirstChild("Plot" .. tostring(s.plotId)) :: Model? or nil
end

local function origin(): CFrame?
	local m = plotModel()
	return if m then m:GetAttribute("Origin") :: any else nil
end

local function placedList(): { any }
	local s = Store.state
	return s and s.furniture and s.furniture.placed or {}
end

local function clearGhost()
	if ghost then
		ghost:Destroy()
		ghost = nil
		highlight = nil
	end
end

local function refreshGhost()
	local id = DecorMode.holding
	local o = origin()
	if not id or not o then
		clearGhost()
		return
	end
	local item = Furniture.ById[id]
	local p = { id = id, x = DecorMode.x, z = DecorMode.z, r = DecorMode.r }
	local ok, why = FurnitureLogic.canPlace(Furniture, CafeLayout, placedList(), p, DecorMode.moving)
	DecorMode.valid, DecorMode.reason = ok, why
	local zone = FurnitureLogic.zoneFor(CafeLayout, FurnitureLogic.rect(Furniture, item, p))
	local y = if zone then FurnitureLogic.floorY(CafeLayout, zone, p.x, p.z, Store.state.shopTier or 1) else 0
	clearGhost()
	local g = FurnitureBuilder.build(id, FurnitureBuilder.placeCF(o, p.x, y, p.z, p.r), nil, true)
	g.Name = "DecorGhost"
	local h = Instance.new("Highlight")
	h.FillColor = if ok then Theme.C("Good") else Theme.C("Strawberry")
	h.OutlineColor = Color3.new(1, 1, 1)
	h.FillTransparency = 0.55
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	h.Parent = g
	g.Parent = workspace
	ghost, highlight = g, h
	placeBtn.BackgroundColor3 = if ok then Theme.C("Matcha") else Theme.C("Stone")
	hint.Text = if ok then "✓ Looks good here!" else (DecorMode.Errors[why or ""] or "Can't go here.")
end

-- Pointer moved to plot-local (x, z): snap and redraw.
function DecorMode.setPointer(lx: number, lz: number)
	local id = DecorMode.holding
	if not id then
		return
	end
	local x, z = FurnitureLogic.snap(Furniture, Furniture.ById[id], DecorMode.r, lx, lz)
	if x ~= DecorMode.x or z ~= DecorMode.z or not ghost then
		DecorMode.x, DecorMode.z = x, z
		refreshGhost()
	end
end

-- First legal spot nearest (lx, lz), so a new piece appears somewhere sensible.
local function nearestLegal(id: string, lx: number, lz: number): (number, number)
	local item = Furniture.ById[id]
	local best, bx, bz = math.huge, lx, lz
	for _, zn in CafeLayout.Zones do
		for x = zn.x0, zn.x1, Furniture.Cell do
			for z = zn.z0, zn.z1, Furniture.Cell do
				local sx, sz = FurnitureLogic.snap(Furniture, item, DecorMode.r, x, z)
				local d = (sx - lx) ^ 2 + (sz - lz) ^ 2
				if d < best and FurnitureLogic.canPlace(Furniture, CafeLayout, placedList(), { id = id, x = sx, z = sz, r = DecorMode.r }, DecorMode.moving) then
					best, bx, bz = d, sx, sz
				end
			end
		end
	end
	return bx, bz
end

local function playerLocal(): (number, number)
	local o = origin()
	local char = game:GetService("Players").LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if o and hrp then
		local p = o:PointToObjectSpace(hrp.Position)
		return p.X, p.Z
	end
	return 0, 20
end

local function hold(id: string, moving: number?, r: number?, x: number?, z: number?)
	DecorMode.holding, DecorMode.moving, DecorMode.r = id, moving, r or 0
	local px, pz = playerLocal()
	DecorMode.x, DecorMode.z = nearestLegal(id, x or px, z or pz)
	if x and z then
		DecorMode.x, DecorMode.z = x, z
	end
	placeBtn.Visible, rotateBtn.Visible = true, true
	storeBtn.Visible = moving ~= nil
	placeBtn.Text = if moving then "✓ Move here" else "✓ Place"
	refreshGhost()
end

local function idle()
	DecorMode.holding, DecorMode.moving = nil, nil
	clearGhost()
	placeBtn.Visible, rotateBtn.Visible, storeBtn.Visible = false, false, false
	hint.Text = "Tap a piece in your café to move, turn or store it."
end

function DecorMode.rotate()
	if not DecorMode.holding then
		return
	end
	DecorMode.r = (DecorMode.r + 1) % 4
	local x, z = FurnitureLogic.snap(Furniture, Furniture.ById[DecorMode.holding :: string], DecorMode.r, DecorMode.x, DecorMode.z)
	DecorMode.x, DecorMode.z = x, z
	AudioController.play("ui_click")
	refreshGhost()
end

function DecorMode.confirm(): boolean
	local id = DecorMode.holding
	if not id then
		return false
	end
	if not DecorMode.valid then
		AudioController.play("gentle_oops")
		toastFn(DecorMode.Errors[DecorMode.reason or ""] or "Can't go here.", "Strawberry")
		return false
	end
	local ok, err
	if DecorMode.moving then
		ok, err = Store.decor("move", DecorMode.moving, DecorMode.x, DecorMode.z, DecorMode.r)
	else
		ok, err = Store.decor("place", id, DecorMode.x, DecorMode.z, DecorMode.r)
	end
	if ok then
		AudioController.play("furniture_place", 0.95 + math.random() * 0.1)
		idle()
	else
		AudioController.play("gentle_oops")
		toastFn(DecorMode.Errors[err or ""] or "Couldn't place that right now.", "Strawberry")
	end
	return ok
end

function DecorMode.store(): boolean
	if not DecorMode.moving then
		return false
	end
	local ok, err = Store.decor("store", DecorMode.moving)
	if ok then
		AudioController.play("ui_open")
		toastFn("📦 Back in storage.", "Cream")
		idle()
	else
		toastFn(DecorMode.Errors[err or ""] or "Couldn't store that.", "Strawberry")
	end
	return ok
end

-- Pick up an already-placed piece (index into state.furniture.placed).
function DecorMode.pickUp(index: number)
	local p = placedList()[index]
	if p then
		AudioController.play("ui_click")
		hold(p.id, index, p.r, p.x, p.z)
	end
end

local function screenToLocal(pos: Vector2): (Vector3?, Instance?)
	local cam = workspace.CurrentCamera
	local o = origin()
	if not cam or not o then
		return nil, nil
	end
	local ray = cam:ViewportPointToRay(pos.X, pos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	if ghost then
		table.insert(ignore, ghost)
	end
	local char = game:GetService("Players").LocalPlayer.Character
	if char then
		table.insert(ignore, char)
	end
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 400, params)
	if not hit then
		return nil, nil
	end
	return o:PointToObjectSpace(hit.Position), hit.Instance
end

local function onPointer(pos: Vector2, tapped: boolean)
	local lp, inst = screenToLocal(pos)
	if not lp then
		return
	end
	if DecorMode.holding then
		DecorMode.setPointer(lp.X, lp.Z)
	elseif tapped and inst then
		local m = inst:FindFirstAncestorOfClass("Model")
		local plot = plotModel()
		if m and plot and m:IsDescendantOf(plot) and m:GetAttribute("Index") then
			DecorMode.pickUp(m:GetAttribute("Index") :: number)
		end
	end
end

-- Enter decorating. itemId = a piece from storage to place now (nil = arrange existing).
function DecorMode.start(itemId: string?, exitFn: (() -> ())?)
	DecorMode.active = true
	onExit = exitFn
	HUD.setDecorOpen(true)
	bar.Visible = true
	Theme.pop(bar)
	if itemId then
		hold(itemId)
	else
		idle()
	end
	for _, c in conns do
		c:Disconnect()
	end
	conns = {
		UserInputService.InputChanged:Connect(function(input, processed)
			if not processed and input.UserInputType == Enum.UserInputType.MouseMovement then
				onPointer(Vector2.new(input.Position.X, input.Position.Y), false)
			end
		end),
		UserInputService.InputBegan:Connect(function(input, processed)
			if processed then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				onPointer(Vector2.new(input.Position.X, input.Position.Y), true)
			elseif input.KeyCode == Enum.KeyCode.R then
				DecorMode.rotate()
			end
		end),
	}
end

function DecorMode.stop()
	DecorMode.active = false
	idle()
	bar.Visible = false
	HUD.setDecorOpen(false)
	for _, c in conns do
		c:Disconnect()
	end
	conns = {}
	if onExit then
		local f = onExit
		onExit = nil
		f()
	end
end

function DecorMode.init(r: Frame, toast: (string, string?) -> ())
	root = r
	toastFn = toast
	-- Top-left, where the coach chip normally sits (hidden while decorating): clear of the
	-- thumbstick, jump button and menu row on every screen size (tests/smoke/run_layout).
	bar = Theme.panel({ Name = "DecorBar", Position = UDim2.fromOffset(12, 10), Size = UDim2.fromOffset(520, 116), Visible = false, ZIndex = 8 })
	Theme.pad(bar, 10)
	hint = Theme.label("", 17, Theme.Heading, Theme.C("Ink"), { Name = "Hint", Size = UDim2.new(1, 0, 0, 30), TextXAlignment = Enum.TextXAlignment.Center })
	hint.Parent = bar
	local row = Instance.new("Frame")
	row.Name = "Buttons"
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(0, 36)
	row.Size = UDim2.new(1, 0, 0, 58)
	Theme.list(row, true, 10, Enum.HorizontalAlignment.Center)
	row.Parent = bar
	rotateBtn = Theme.button("⟳ Turn", "Taro", DecorMode.rotate, { Name = "Rotate", Size = UDim2.fromOffset(110, 56), LayoutOrder = 1 })
	rotateBtn.Parent = row
	placeBtn = Theme.button("✓ Place", "Matcha", function() DecorMode.confirm() end, { Name = "Place", Size = UDim2.fromOffset(140, 56), LayoutOrder = 2 })
	placeBtn.Parent = row
	storeBtn = Theme.button("📦 Store", "Cream", function() DecorMode.store() end, { Name = "Store", Size = UDim2.fromOffset(110, 56), LayoutOrder = 3 })
	storeBtn.Parent = row
	Theme.button("Done", "Strawberry", DecorMode.stop, { Name = "Done", Size = UDim2.fromOffset(100, 56), LayoutOrder = 4 }).Parent = row
	local scale = Instance.new("UIScale")
	scale.Parent = bar
	local function fit()
		local slot = HUD.decorSlot
		bar.Position = UDim2.fromOffset(slot.x, slot.y)
		scale.Scale = slot.scale
	end
	HUD.onLayout = fit
	fit()
	bar.Parent = root
	-- A rebuilt café (after a place/move) keeps the ghost honest about overlaps.
	Store.onChange(function()
		if DecorMode.active and DecorMode.holding then
			refreshGhost()
		end
	end)
end

return DecorMode
