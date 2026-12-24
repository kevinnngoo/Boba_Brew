--!strict
-- v0.7 staff: visible NPC employees in each player's shop. Rules live in ShopSession/EmployeeLogic;
-- this service spawns the NPCs and runs their little routines:
--   Cashier   greets each guest who orders (patience/tip perks are applied by ShopSession).
--   Server    walks a furniture-proof lane to a table when a seated guest finishes; collects the seat tip.
--   Junior Barista  takes the 2nd guest in line to the pickup window and makes a starter drink, only
--             while the owner is in their café and recently did something meaningful (anti-AFK).
--
-- rc1 polish: role aprons + badges + props, waving/shaking arm animations, staff speech that waits
-- for guests to finish talking, routes on CafeLayout paths (Logic/StaffRoute), and a watchdog that
-- snaps a staff member back to their post if a routine ever runs too long (never permanently stuck).

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Employees = require(Shared.Config.Employees)
local Recipes = require(Shared.Config.Recipes)
local Palette = require(Shared.Config.Palette)
local CafeLayout = require(Shared.Config.CafeLayout)
local EmployeeLogic = require(Shared.Logic.EmployeeLogic)
local StaffRoute = require(Shared.Logic.StaffRoute)

local Services = script.Parent
local PlayerDataService = require(Services.PlayerDataService)
local WorldService = require(Services.WorldService)
local CustomerService = require(Services.CustomerService)
local OrderService = require(Services.OrderService)
local BobaAnalytics = require(Services.BobaAnalytics)

local EmployeeService = {}

type ShopStaff = {
	plot: any,
	npcs: { [string]: any },
	folder: Folder,
	running: boolean,
	busy: { [string]: number }, -- id -> routine token (0 = idle)
	quietUntil: number, -- staff wait to speak until this os.clock()
}

local shops: { [Player]: ShopStaff } = {}
local rng = Random.new()
local Npc = CustomerService.npc
local H = Employees.Helper
local ROUTINE_LIMIT = { server = 40, junior_barista = 120, cashier = 12 }
local SPEECH_GAP = 2.6

local function C(hex: string): Color3
	return Color3.fromHex(hex)
end

local function pick<T>(list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

local function E(id: string): any
	return EmployeeLogic.find(Employees, id)
end

-- ------------------------------------------------------------------ building
local function prop(npc: any, name: string, size: Vector3, color: Color3, attach: BasePart, offset: CFrame, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	if shape then
		p.Shape = shape
	end
	p.CFrame = attach.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = attach
	w.Part1 = p
	w.Parent = p
	p.Parent = npc.model
	return p
end

-- Swap the right arm's rigid weld for a Weld we can rotate (wave / shake).
local function armWeld(npc: any, torso: BasePart): Weld?
	local arm = npc.rightArm :: BasePart
	for _, c in arm:GetChildren() do
		if c.ClassName == "WeldConstraint" then
			c:Destroy()
		end
	end
	local w = Instance.new("Weld")
	w.Name = "ArmWeld"
	w.Part0 = torso
	w.Part1 = arm
	w.C0 = CFrame.new(1.45, -0.05, 0)
	w.Parent = arm
	return w
end

local function buildStaff(e: any, cf: CFrame, folder: Instance): any
	local look = e.look
	local npc = Npc.build({ id = e.id, name = e.npcName, skin = look.skin, shirt = look.shirt, hair = look.hair, accessory = look.accessory }, cf)
	npc.model.Name = "Staff_" .. e.id
	npc.model:SetAttribute("Staff", e.id)
	npc.state = "working"
	-- Staff bubbles sit higher and in a warm frame so they read apart from customers'.
	npc.speechGui.StudsOffsetWorldSpace = Vector3.new(0, 4.8, 0)
	local frame = npc.speech.Parent :: Frame
	frame.BackgroundColor3 = C(Palette.Cream)
	local stroke = frame:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = C(look.apron or Palette.BrownSugar)
		stroke.Thickness = 3
	end
	local torso = npc.model:FindFirstChild("Torso") :: BasePart?
	if torso then
		local apron = prop(npc, "Apron", Vector3.new(1.7, 1.7, 0.1), C(look.apron or Palette.CreamLight), torso, CFrame.new(0, -0.15, -0.63))
		apron.Material = Enum.Material.Fabric
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 50
		gui.LightInfluence = 0.5
		local dark = look.apron == "#3B2A22"
		local tag = Instance.new("TextLabel")
		tag.Name = "NameTag"
		tag.BackgroundTransparency = 1
		tag.Size = UDim2.fromScale(1, 0.38)
		tag.Position = UDim2.fromScale(0, 0.08)
		tag.Font = Enum.Font.FredokaOne
		tag.TextScaled = true
		tag.TextColor3 = if dark then C(Palette.CreamLight) else C(Palette.Ink)
		tag.Text = e.npcName
		tag.Parent = gui
		local badge = Instance.new("TextLabel")
		badge.Name = "Badge"
		badge.BackgroundTransparency = 1
		badge.Size = UDim2.fromScale(1, 0.4)
		badge.Position = UDim2.fromScale(0, 0.5)
		badge.TextScaled = true
		badge.Text = look.badge or ""
		badge.Parent = gui
		gui.Parent = apron
		if look.bowtie then
			prop(npc, "BowTie", Vector3.new(0.7, 0.35, 0.12), C(Palette.Strawberry), torso, CFrame.new(0, 0.82, -0.66))
		end
		npc.armWeld = armWeld(npc, torso)
		if look.tray then
			-- Round tray on the left hand.
			local left = npc.model:FindFirstChild("LeftArm") :: BasePart?
			if left then
				prop(npc, "Tray", Vector3.new(0.12, 1.8, 1.8), C(Palette.CreamLight), left, CFrame.new(0, -0.95, -0.6) * CFrame.Angles(0, 0, math.pi / 2), Enum.PartType.Cylinder)
			end
		end
		if look.shaker then
			-- Silver shaker in the right hand (moves with the arm weld when shaking).
			prop(npc, "Shaker", Vector3.new(1.1, 0.6, 0.6), Color3.fromRGB(225, 225, 232), npc.rightArm, CFrame.new(0, -1.05, -0.35) * CFrame.Angles(0, 0, math.pi / 2), Enum.PartType.Cylinder)
		end
	end
	npc.model.Parent = folder
	return npc
end

-- ------------------------------------------------------------------ small animations
local function wave(npc: any)
	local w = npc.armWeld :: Weld?
	if not w then
		return
	end
	local up = CFrame.new(1.45, -0.05, 0) * CFrame.new(0, 0.9, 0) * CFrame.Angles(0, 0, 2.5) * CFrame.new(0, -0.9, 0)
	TweenService:Create(w, TweenInfo.new(0.25, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, 3, true), { C0 = up }):Play()
	task.delay(1.6, function()
		w.C0 = CFrame.new(1.45, -0.05, 0)
	end)
end

local function shake(npc: any, seconds: number)
	local w = npc.armWeld :: Weld?
	if not w then
		return
	end
	local base = CFrame.new(1.45, -0.05, 0)
	local reps = math.max(1, math.floor(seconds / 0.24))
	TweenService:Create(w, TweenInfo.new(0.12, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, reps, true), { C0 = base * CFrame.new(0, 0.5, -0.4) }):Play()
	task.delay(seconds, function()
		w.C0 = base
	end)
end

-- Staff speak one at a time and never over a guest who just started talking.
local function speak(st: ShopStaff, npc: any, text: string, seconds: number?)
	local now = os.clock()
	if now < st.quietUntil then
		task.wait(st.quietUntil - now)
	end
	if not st.running or not npc.model.Parent then
		return
	end
	st.quietUntil = os.clock() + SPEECH_GAP
	Npc.say(npc, text, seconds or 3)
end

-- ------------------------------------------------------------------ positions
local function postFor(st: ShopStaff, e: any): CFrame
	return st.plot.staffPosts[e.post]
end

local function toWorld(st: ShopStaff, xz: { number }, y: number): CFrame
	return st.plot.origin * CFrame.new(xz[1], y, xz[2])
end

-- Run a routine with a watchdog: if it hasn't finished in `limit` seconds the NPC is put back at
-- its post and marked idle, so a staff member can never stay stuck.
local function routine(st: ShopStaff, id: string, fn: () -> ())
	local token = (st.busy[id] or 0) + 1
	st.busy[id] = token
	task.delay(ROUTINE_LIMIT[id] or 60, function()
		if st.running and st.busy[id] == token then
			local npc = st.npcs[id]
			if npc and npc.model.Parent then
				npc.root.CFrame = postFor(st, E(id)) * CFrame.new(0, 2.1, 0)
			end
			st.busy[id] = 0
		end
	end)
	local ok, err = pcall(fn)
	if not ok then
		warn("[Boba staff] " .. id .. " routine error: " .. tostring(err))
	end
	if st.busy[id] == token then
		st.busy[id] = 0
	end
end

local function isBusy(st: ShopStaff, id: string): boolean
	return (st.busy[id] or 0) ~= 0
end

-- Spawn NPCs for staff who are hired and working in this tier; remove any who are not.
local function sync(player: Player, greetNew: boolean?)
	local st = shops[player]
	local s = OrderService.getSession(player)
	if not st or not s then
		return
	end
	for _, e in Employees.List do
		local working = s:isWorking(e.id)
		local npc = st.npcs[e.id]
		if working and not npc then
			npc = buildStaff(e, postFor(st, e), st.folder)
			st.npcs[e.id] = npc
			if greetNew then
				task.spawn(function()
					speak(st, npc, pick(e.lines.hired), 4)
					wave(npc)
				end)
			end
		elseif not working and npc then
			npc.model:Destroy()
			st.npcs[e.id] = nil
		end
	end
end

-- ------------------------------------------------------------------ routines
local function cashierGreet(player: Player, _guest: any)
	local st = shops[player]
	local npc = st and st.npcs.cashier
	if not st or not npc or isBusy(st, "cashier") then
		return
	end
	routine(st, "cashier", function()
		-- The guest's own greeting shows for 3 s: wait for it, then greet.
		st.quietUntil = math.max(st.quietUntil, os.clock() + 3.2)
		speak(st, npc, pick(E("cashier").lines.greet), 3)
		wave(npc)
		local s = OrderService.getSession(player)
		if s then
			s:staffWorked("cashier")
		end
	end)
end

-- Floor height at a plot-local point: the tier-2 deck is raised (the Server only works from tier 2).
local function floorAt(xz: { number }): number
	local p = CafeLayout.Patio
	return if xz[1] >= p.x0 and xz[1] <= p.x1 and xz[2] >= p.z0 and xz[2] <= p.z1 then p.y else 0
end

local function walkRoute(st: ShopStaff, npc: any, route: { { number } }): boolean
	for _, pt in route do
		if not st.running or not npc.model.Parent then
			return false
		end
		if not Npc.walkTo(npc, toWorld(st, pt, floorAt(pt))) then
			return false
		end
	end
	return true
end

local function serverVisit(player: Player, seat: CFrame)
	local st = shops[player]
	local s = OrderService.getSession(player)
	if not st or not s then
		return
	end
	local coins = s:seatTip()
	if coins <= 0 then
		return
	end
	s:staffWorked("server")
	PlayerDataService.markDirty(player)
	OrderService.pushState(player)
	local e = E("server")
	OrderService.fx(player, "staff", { kind = "seatTip", coins = coins, name = e.npcName })
	local npc = st.npcs.server
	if not npc or isBusy(st, "server") then
		return
	end
	routine(st, "server", function()
		local post = postFor(st, e)
		local local3 = st.plot.origin:PointToObjectSpace(seat.Position)
		local route = StaffRoute.toSeat(CafeLayout, { local3.X, local3.Z })
		-- Skip the post (we're standing on it) and walk the lane to the table.
		local out = { route[2], route[3], route[4] }
		if walkRoute(st, npc, out) then
			Npc.face(npc, CFrame.lookAt(npc.root.Position, Vector3.new(seat.Position.X, npc.root.Position.Y, seat.Position.Z)))
			speak(st, npc, pick(e.lines.visit), 3)
			wave(npc)
			Npc.hearts(npc, 1)
			task.wait(2.2)
		end
		walkRoute(st, npc, { route[3], route[2], route[1] })
		if npc.model.Parent then
			Npc.face(npc, post)
		end
	end)
end

local function runHelper(player: Player, st: ShopStaff, guest: any)
	routine(st, "junior_barista", function()
		local s = OrderService.getSession(player)
		local npc = st.npcs.junior_barista
		local e = E("junior_barista")
		local order = s and s:helperOrder(function()
			return rng:NextNumber()
		end)
		if not s or not npc or not order or not CustomerService.toPickup(player, guest, order) then
			return
		end
		speak(st, npc, pick(e.lines.start), 3)
		local mods = OrderService.mods(player)
		local work = H.workSeconds * (mods.helperWorkMult or 1)
		local started = os.clock()
		while os.clock() - started < work do
			shake(npc, 2)
			task.wait(3)
			if not st.running or not CustomerService.isAlive(player, guest) then
				return
			end
		end
		local recipe = Recipes.ById[order.recipeId]
		local coins = s:helperServe(order)
		if coins > 0 and CustomerService.handOff(player, guest, EmployeeLogic.drinkFor(recipe, order), order.recipeId, H.stars) then
			s:staffWorked("junior_barista")
			OrderService.guestServed(player, guest.def, false)
			speak(st, npc, pick(e.lines.done), 3)
			Npc.hop(npc)
			PlayerDataService.markDirty(player)
			BobaAnalytics.event(player, "HelperServed", 1, { recipe = order.recipeId })
			OrderService.fx(player, "staff", { kind = "helped", coins = coins, recipeId = order.recipeId, name = e.npcName })
			OrderService.pushState(player)
		end
		task.wait(H.restSeconds)
	end)
end

-- Bao helps only while the owner is in their café and did something meaningful recently.
function EmployeeService.ownerWorking(player: Player): boolean
	return EmployeeLogic.ownerActive(H, os.clock(), OrderService.lastActive(player)) and WorldService.inOwnShop(player)
end

local function tick(player: Player, st: ShopStaff)
	local s = OrderService.getSession(player)
	if not s then
		return
	end
	-- Helper: one drink at a time.
	if st.npcs.junior_barista and not isBusy(st, "junior_barista") and s:isWorking("junior_barista") and EmployeeService.ownerWorking(player) then
		local guest = CustomerService.helperCandidate(player)
		if guest then
			task.spawn(runHelper, player, st, guest)
		end
	end
	-- Idle staff drift back to their post if anything ever left them elsewhere.
	for id, npc in st.npcs do
		if not isBusy(st, id) and npc.model.Parent then
			local post = postFor(st, E(id))
			local flat = npc.root.Position - (post.Position + Vector3.new(0, 2.1, 0))
			if Vector3.new(flat.X, 0, flat.Z).Magnitude > 1 then
				npc.root.CFrame = post * CFrame.new(0, 2.1, 0)
			end
		end
	end
end

local function loop(player: Player, st: ShopStaff)
	while st.running do
		task.wait(1)
		if st.running then
			local ok, err = pcall(tick, player, st)
			if not ok then
				warn("[Boba staff] tick error: " .. tostring(err))
			end
		end
	end
end

-- ------------------------------------------------------------------ lifecycle
local function onJoin(player: Player, plot: any, _data: any)
	if shops[player] then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Staff"
	folder.Parent = plot.model
	local st: ShopStaff = { plot = plot, npcs = {}, folder = folder, running = true, busy = {}, quietUntil = 0 }
	shops[player] = st
	sync(player, false)
	task.spawn(loop, player, st)
end

local function onLeave(player: Player)
	local st = shops[player]
	if not st then
		return
	end
	st.running = false
	st.folder:Destroy()
	shops[player] = nil
end

function EmployeeService.Init() end

function EmployeeService.Start()
	table.insert(OrderService.joinHooks, onJoin)
	table.insert(OrderService.shopHooks, function(player: Player, kind: string, _id: string)
		if kind == "hire" or kind == "expand" then
			sync(player, true)
		end
	end)
	table.insert(CustomerService.listeners.ordered, function(player: Player, guest: any)
		local s = OrderService.getSession(player)
		if s and s:isWorking("cashier") then
			cashierGreet(player, guest)
		end
	end)
	table.insert(CustomerService.listeners.sipDone, serverVisit)
	Players.PlayerRemoving:Connect(onLeave)
end

-- Re-sync after Studio test tools edit data directly.
function EmployeeService.sync(player: Player)
	sync(player, true)
end

EmployeeService._buildStaff = buildStaff -- preview renders only

function EmployeeService._shop(player: Player): ShopStaff? -- headless tests only
	return shops[player]
end

return EmployeeService
