--!strict
-- v0.7 staff: visible NPC employees in each player's shop. Rules live in ShopSession/EmployeeLogic;
-- this service spawns the NPCs and runs their little routines:
--   Cashier   greets each guest who orders (patience/tip perks are applied by ShopSession).
--   Server    walks to a table when a seated guest finishes and collects the seat tip.
--   Junior Barista  takes the 2nd guest in line to the pickup window and makes a starter drink,
--             only while the owner is actively making drinks (anti-AFK).

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Employees = require(Shared.Config.Employees)
local Recipes = require(Shared.Config.Recipes)
local Palette = require(Shared.Config.Palette)
local EmployeeLogic = require(Shared.Logic.EmployeeLogic)

local Services = script.Parent
local PlayerDataService = require(Services.PlayerDataService)
local CustomerService = require(Services.CustomerService)
local OrderService = require(Services.OrderService)
local BobaAnalytics = require(Services.BobaAnalytics)

local EmployeeService = {}

type Staff = { [string]: any }
type ShopStaff = {
	plot: any,
	npcs: { [string]: any },
	folder: Folder,
	running: boolean,
	helperBusy: boolean,
	serverBusy: boolean,
}

local shops: { [Player]: ShopStaff } = {}
local rng = Random.new()
local Npc = CustomerService.npc
local H = Employees.Helper

local function C(hex: string): Color3
	return Color3.fromHex(hex)
end

local function pick<T>(list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

-- ------------------------------------------------------------------ building
local function buildStaff(e: any, cf: CFrame, folder: Instance): any
	local def = {
		id = e.id,
		name = e.npcName,
		skin = e.look.skin,
		shirt = e.look.shirt,
		hair = e.look.hair,
		accessory = e.look.accessory,
	}
	local npc = Npc.build(def, cf)
	npc.model.Name = "Staff_" .. e.id
	npc.model:SetAttribute("Staff", e.id)
	npc.state = "working"
	-- Cream apron with their name on it (no floating name tag to crowd the speech bubbles).
	local torso = npc.model:FindFirstChild("Torso") :: BasePart?
	if torso then
		local apron = Instance.new("Part")
		apron.Name = "Apron"
		apron.Size = Vector3.new(1.7, 1.7, 0.1)
		apron.Color = C(Palette.CreamLight)
		apron.Material = Enum.Material.Fabric
		apron.CanCollide = false
		apron.CanQuery = false
		apron.CanTouch = false
		apron.Massless = true
		apron.CFrame = torso.CFrame * CFrame.new(0, -0.15, -0.63)
		local w = Instance.new("WeldConstraint")
		w.Part0 = torso
		w.Part1 = apron
		w.Parent = apron
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 50
		gui.LightInfluence = 0.5
		local tag = Instance.new("TextLabel")
		tag.Name = "NameTag"
		tag.BackgroundTransparency = 1
		tag.Size = UDim2.fromScale(1, 0.4)
		tag.Position = UDim2.fromScale(0, 0.1)
		tag.Font = Enum.Font.FredokaOne
		tag.TextScaled = true
		tag.TextColor3 = C(Palette.Ink)
		tag.Text = e.npcName
		tag.Parent = gui
		gui.Parent = apron
		apron.Parent = npc.model
	end
	npc.model.Parent = folder
	return npc
end

local function postFor(st: ShopStaff, e: any): CFrame
	return st.plot.staffPosts[e.post]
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
				Npc.say(npc, pick(e.lines.hired), 4)
				Npc.hop(npc)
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
	if not npc then
		return
	end
	local e = EmployeeLogic.find(Employees, "cashier") :: any
	task.wait(1.2) -- let the guest's own greeting show first
	if npc.model.Parent then
		Npc.say(npc, pick(e.lines.greet), 3)
		Npc.hop(npc)
	end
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
	PlayerDataService.markDirty(player)
	OrderService.pushState(player)
	local npc = st.npcs.server
	local e = EmployeeLogic.find(Employees, "server") :: any
	OrderService.fx(player, "staff", { kind = "seatTip", coins = coins, name = e.npcName })
	if not npc or st.serverBusy then
		return
	end
	-- Walk out past the end of the queue, then stand beside the guest's seat; then back to the post.
	st.serverBusy = true
	local post = postFor(st, e)
	local side = seat * CFrame.new(2, 0, 0)
	local lane = st.plot.origin * CFrame.new(-5, 0, 25.5)
	local ok = Npc.walkTo(npc, lane) and Npc.walkTo(npc, side)
	if ok and st.running then
		Npc.face(npc, CFrame.lookAt(side.Position, seat.Position))
		Npc.say(npc, pick(e.lines.visit), 3)
		Npc.hop(npc)
		Npc.hearts(npc, 1)
		task.wait(2.5)
		if st.running and npc.model.Parent then
			Npc.walkTo(npc, lane)
			Npc.walkTo(npc, post)
			Npc.face(npc, post)
		end
	end
	st.serverBusy = false
end

local function runHelper(player: Player, st: ShopStaff, guest: any)
	local s = OrderService.getSession(player)
	local npc = st.npcs.junior_barista
	local e = EmployeeLogic.find(Employees, "junior_barista") :: any
	local order = s and s:helperOrder(function()
		return rng:NextNumber()
	end)
	if not s or not npc or not order or not CustomerService.toPickup(player, guest, order) then
		st.helperBusy = false
		return
	end
	Npc.say(npc, pick(e.lines.start), 3)
	local started = os.clock()
	while os.clock() - started < H.workSeconds do
		task.wait(3)
		if not st.running or not CustomerService.isAlive(player, guest) then
			st.helperBusy = false
			return
		end
		Npc.hop(npc) -- shake shake
	end
	local recipe = Recipes.ById[order.recipeId]
	local coins = s:helperServe(order)
	if coins > 0 and CustomerService.handOff(player, guest, EmployeeLogic.drinkFor(recipe, order), order.recipeId, H.stars) then
		Npc.say(npc, pick(e.lines.done), 3)
		Npc.hop(npc)
		PlayerDataService.markDirty(player)
		BobaAnalytics.event(player, "HelperServed", 1, { recipe = order.recipeId })
		OrderService.fx(player, "staff", { kind = "helped", coins = coins, recipeId = order.recipeId, name = e.npcName })
		OrderService.pushState(player)
	end
	task.wait(H.restSeconds)
	st.helperBusy = false
end

local function helperLoop(player: Player, st: ShopStaff)
	while st.running do
		task.wait(1)
		local s = OrderService.getSession(player)
		if st.running and s and not st.helperBusy and st.npcs.junior_barista and s:isWorking("junior_barista")
			and EmployeeLogic.ownerActive(H, os.clock(), OrderService.lastActive(player)) then
			local guest = CustomerService.helperCandidate(player)
			if guest then
				st.helperBusy = true
				task.spawn(runHelper, player, st, guest)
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
	local st: ShopStaff = { plot = plot, npcs = {}, folder = folder, running = true, helperBusy = false, serverBusy = false }
	shops[player] = st
	sync(player, false)
	task.spawn(helperLoop, player, st)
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
