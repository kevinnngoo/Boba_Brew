--!strict
-- Thin Roblox wrapper around the pure ShopSession: remotes, validation (types, rate limits,
-- ownership, distance), held-cup visuals, customer reactions, analytics and state sync.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared.Net)
local Recipes = require(Shared.Config.Recipes)
local Ingredients = require(Shared.Config.Ingredients)
local Economy = require(Shared.Config.Economy)
local Themes = require(Shared.Config.Themes)
local MenuConfig = require(Shared.Config.Menu)
local Cups = require(Shared.Config.Cups)
local Employees = require(Shared.Config.Employees)
local Customers = require(Shared.Config.Customers)
local Furniture = require(Shared.Config.Furniture)
local JournalConfig = require(Shared.Config.Journal)
local Journal = require(Shared.Logic.Journal)
local CozyConfig = require(Shared.Config.Cozy)
local CozyLogic = require(Shared.Logic.Cozy)
local ShopSession = require(Shared.Logic.ShopSession)
local DrinkLogic = require(Shared.Logic.DrinkLogic)
local EconomyLogic = require(Shared.Logic.EconomyLogic)
local RateLimiter = require(Shared.Logic.RateLimiter)
local CupBuilder = require(Shared.CupBuilder)

local Services = script.Parent
local PlayerDataService = require(Services.PlayerDataService)
local WorldService = require(Services.WorldService)
local CustomerService = require(Services.CustomerService)
local BobaAnalytics = require(Services.BobaAnalytics)

local OrderService = {}

local deps = { Ingredients = Ingredients, Recipes = Recipes, Economy = Economy, Themes = Themes, Employees = Employees, Menu = MenuConfig }
local lastActive: { [Player]: number } = {} -- os.clock() of the last accepted drink action (staff anti-AFK)
local sessions: { [Player]: any } = {}
local rng = Random.new()
local actLimiter = RateLimiter.new(14, 7)
local shopLimiter = RateLimiter.new(5, 1.5)
local miscLimiter = RateLimiter.new(5, 1)

local STATION_FOR: { [string]: string } = {
	cup = "Brewer",
	brewStart = "Brewer",
	brewFinish = "Brewer",
	addin = "Mixins",
	topping = "Toppings",
	ice = "IceSugar",
	sweet = "IceSugar",
	shakeStart = "ShakeSeal",
	shakeFinish = "ShakeSeal",
	seal = "ShakeSeal",
	lab = "ShakeSeal", -- Recipe Lab notebook sits on the shaker bench
	serve = "Counter",
	remove = "", -- allowed anywhere in your shop (undo)
	trash = "",
}
local STATION_RANGE = 13

local StateEvent: RemoteEvent
local FxEvent: RemoteEvent

-- ------------------------------------------------------------------ helpers
local function today(): number
	return os.time() // 86400 -- UTC day number
end

local function specialFor(player: Player): string?
	local s = sessions[player]
	return s and s:dailySpecial(today())
end

-- 0.7.1 Cozy rating: recomputed from the saved furniture/finishes/theme on every state push (cheap).
local function cozyFor(player: Player): any?
	local data = PlayerDataService.get(player)
	if not data then
		return nil
	end
	return CozyLogic.compute(CozyConfig, Furniture, data.furniture and data.furniture.placed, data.finish, data.cosmetics.equipped.theme, Themes.Default, data.cups and data.cups.equipped)
end
OrderService.cozyFor = cozyFor

local function pushState(player: Player)
	local s = sessions[player]
	local data = PlayerDataService.get(player)
	if not s or not data then
		return
	end
	local into, need = EconomyLogic.levelProgress(Economy, data.xp)
	local order = s.order
	local cozy = cozyFor(player)
	if cozy and s.cozyLevel ~= nil and cozy.level ~= s.cozyLevel then
		FxEvent:FireClient(player, "cozy", { level = cozy.level, up = cozy.level > s.cozyLevel, name = cozy.name, icon = cozy.icon, tip = cozy.tip, patience = cozy.patience })
		if cozy.level > s.cozyLevel then
			BobaAnalytics.event(player, "CozyLevel", cozy.level, { name = cozy.name })
		end
	end
	if cozy and cozy.level ~= s.cozyLevel then
		s.cozyLevel = cozy.level
		CustomerService.configure(player, s:perk("patience") + cozy.patience, s:queueSize())
	end
	StateEvent:FireClient(player, {
		coins = data.coins,
		xp = data.xp,
		level = s:level(),
		levelInto = into,
		levelNeed = need,
		reputation = data.reputation,
		order = order and {
			id = order.id,
			recipeId = order.recipeId,
			cup = order.cup,
			ice = order.ice,
			sweet = order.sweet,
			customer = CustomerService.customerName(player),
		} or nil,
		drink = DrinkLogic.snapshot(s.drink),
		recipes = data.recipes,
		upgrades = data.upgrades,
		shopTier = data.shopTier,
		theme = data.cosmetics.equipped.theme,
		ownedCosmetics = data.cosmetics.owned,
		tutorial = data.tutorial,
		settings = data.settings,
		stats = data.stats,
		special = s:dailySpecial(today()),
		streak = s.streak,
		collections = data.collections,
		furniture = data.furniture,
		finish = data.finish,
		cozy = cozy,
		cups = data.cups,
		menu = { off = data.menu and data.menu.off or {}, info = s:menuInfo(), min = s:menuMin() },
		employees = data.employees,
		staffWork = data.staffWork,
		journal = data.journal,
		hints = data.hints,
		titles = data.titles,
		photos = data.photos,
		event = OrderService.eventView and OrderService.eventView(player) or nil,
		plotId = (WorldService.get(player) or {} :: any).id,
		memoryOnly = PlayerDataService.isMemoryOnly(),
	})
end

-- 0.7.2 the player's equipped cup design (falls back to the classic clear cup).
local function cupDesign(player: Player): any?
	local data = PlayerDataService.get(player)
	local id = data and data.cups and data.cups.equipped
	local d = id and Cups.ById[id]
	return if d and data.cups.owned[id] then d else nil
end
OrderService.cupDesign = cupDesign

local function updateHeldCup(player: Player)
	local char = player.Character
	if not char then
		return
	end
	local old = char:FindFirstChild("HeldCup")
	if old then
		old:Destroy()
	end
	local s = sessions[player]
	if not s or s.drink.cup == nil then
		return
	end
	local hand = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")) :: BasePart?
	if not hand then
		return
	end
	local snap = DrinkLogic.snapshot(s.drink)
	local match = DrinkLogic.matchRecipe(deps, s.drink)
	local cup = CupBuilder.build(snap, { recipeId = match and match.id, anchored = false, design = cupDesign(player) })
	cup.Name = "HeldCup"
	cup:ScaleTo(0.3)
	local down = if hand.Name == "RightHand" then -0.35 else -1.1
	cup:PivotTo(hand.CFrame * CFrame.new(0, down, -0.4))
	local w = Instance.new("WeldConstraint")
	w.Part0 = hand
	w.Part1 = cup.PrimaryPart
	w.Parent = cup
	cup.Parent = char
end

local function refreshMenu(player: Player)
	local plot = WorldService.get(player)
	local s = sessions[player]
	if not plot or not s then
		return
	end
	s.boardSpecial = s:dailySpecial(today())
	WorldService.setMenu(plot, s:menuRecipes(), s.boardSpecial)
	WorldService.applyCosmetics(plot, s.data.upgrades, s.data.shopTier, s.data.cosmetics.equipped.theme, s.data.finish)
	local cozy = cozyFor(player)
	CustomerService.configure(player, s:perk("patience") + (cozy and cozy.patience or 0), s:queueSize())
end

local function spawnAtShop(player: Player, char: Model)
	local plot = WorldService.get(player)
	if not plot then
		return
	end
	task.defer(function()
		local hrp = char:WaitForChild("HumanoidRootPart", 5)
		if hrp and char.Parent then
			char:PivotTo(plot.spawnCF)
		end
		updateHeldCup(player)
	end)
end

-- ------------------------------------------------------------------ customer journal
local journalDeps = { Furniture = Furniture, Recipes = Recipes, Cups = Cups }

-- Tell the client about familiarity level-ups (and their rewards). Rewards were already granted.
local function journalFx(player: Player, ups: { any })
	if #ups == 0 then
		return
	end
	PlayerDataService.markDirty(player)
	for _, up in ups do
		FxEvent:FireClient(player, "journal", up)
		BobaAnalytics.event(player, "JournalLevel", up.level, { customer = up.customerId })
	end
end

local function journalServe(player: Player, def: any)
	local data = PlayerDataService.get(player)
	if data and def then
		journalFx(player, Journal.serve(Customers, JournalConfig, journalDeps, data, def.id))
	end
end

-- ------------------------------------------------------------------ customer hooks
local function onCustomerArrive(player: Player, def: any)
	local s = sessions[player]
	local data = PlayerDataService.get(player)
	if not s or not data then
		return nil
	end
	-- Only the very first order is the scripted tutorial order (Classic, infinite patience).
	-- After that, orders are normal even if the player never taps the coach's "Got it".
	local tutorial = not data.tutorial.done and (data.stats.served or 0) == 0
	-- A new UTC day may have started since the chalkboard was drawn.
	local plot = WorldService.get(player)
	if plot and s.boardSpecial ~= specialFor(player) then
		s.boardSpecial = specialFor(player)
		WorldService.setMenu(plot, s:menuRecipes(), s.boardSpecial)
	end
	local order = s:newOrder(function()
		return rng:NextNumber()
	end, Journal.favorites(JournalConfig, data, def), if tutorial then Recipes.TutorialRecipeId else nil, os.clock(), specialFor(player))
	local regular = Journal.isRegular(JournalConfig, data, def.id)
	journalFx(player, Journal.meet(Customers, JournalConfig, journalDeps, data, def.id))
	if tutorial and data.tutorial.step < 1 then
		data.tutorial.step = 1
		BobaAnalytics.funnel(player, 2, "FirstOrder")
	end
	pushState(player)
	-- Regulars greet you like an old friend (Config/Customers `usual` lines).
	local greet = if regular and def.usual and #def.usual > 0 then def.usual[rng:NextInteger(1, #def.usual)] else nil
	-- 0.7.2 menu choice: a guest whose favourite is on the menu (and gets it) is delighted and tips extra.
	order.favorite = not tutorial and def.favorites ~= nil and table.find(def.favorites, order.recipeId) ~= nil
	if order.favorite and not greet then
		greet = MenuConfig.FavoriteLines[rng:NextInteger(1, #MenuConfig.FavoriteLines)]
	end
	return {
		id = order.id,
		recipeId = order.recipeId,
		cup = order.cup,
		ice = order.ice,
		sweet = order.sweet,
		tutorial = tutorial,
		greet = greet,
		vip = def.rarity == "rare",
		favorite = order.favorite,
	}
end

local function onCustomerLeave(player: Player)
	local s = sessions[player]
	if s then
		s:clearOrder()
		pushState(player)
	end
end

-- ------------------------------------------------------------------ remote handlers
local function handleServe(player: Player): (boolean, string?)
	local s = sessions[player]
	local data = PlayerDataService.get(player) :: any
	if not CustomerService.isWaitingAtCounter(player) then
		return false, "no_customer"
	end
	local snapshot = DrinkLogic.snapshot(s.drink)
	local guest = CustomerService.frontDef(player)
	local gm = Journal.mods(JournalConfig, data, guest)
	local em = OrderService.mods(player)
	local result = s:serve(os.clock(), specialFor(player), {
		eventBonus = em.coinBonus or 0,
		guestBonus = gm.guestBonus,
		guestTip = gm.guestTip,
		cozyTip = (cozyFor(player) or { tip = 0 }).tip,
	})
	if not result.ok then
		return false, result.err
	end
	updateHeldCup(player)
	CustomerService.react(player, result, snapshot)
	if result.accepted then
		PlayerDataService.markDirty(player)
		if result.firstServe then
			BobaAnalytics.funnel(player, 5, "FirstServe")
			if not data.tutorial.done then
				data.tutorial.step = 2 -- show recipe book + upgrade intro next
			end
		end
		BobaAnalytics.event(player, "DrinkServed", result.evaluation.stars, { recipe = result.recipeId })
		if result.leveledUp then
			BobaAnalytics.event(player, "LevelReached", result.level)
			refreshMenu(player)
		end
		if result.masteryUp then
			BobaAnalytics.event(player, "RecipeMastery", result.masteryUp, { recipe = result.recipeId })
		end
		if result.collection then
			BobaAnalytics.event(player, "CollectionComplete", 1, { tier = result.collection })
		end
		if guest then
			OrderService.guestServed(player, guest, true)
		end
		for _, hook in OrderService.serveHooks do
			hook(player, result)
		end
	else
		BobaAnalytics.event(player, "DrinkRemake", 1, { recipe = result.recipeId })
	end
	FxEvent:FireClient(player, "served", {
		accepted = result.accepted,
		stars = result.evaluation.stars,
		accuracy = result.evaluation.accuracy,
		quality = result.evaluation.quality,
		missing = result.evaluation.missing,
		extras = result.evaluation.extras,
		notes = result.evaluation.notes,
		coins = result.coins,
		xp = result.xp,
		tip = result.tip,
		bonus = result.bonus,
		recipeId = result.recipeId,
		leveledUp = result.leveledUp,
		level = result.level,
		streak = result.streak,
		special = result.special,
		masteryCoins = result.masteryCoins,
		streakCoins = result.streakCoins,
		specialCoins = result.specialCoins,
		eventCoins = result.eventCoins,
		guestCoins = result.guestCoins,
		vip = guest ~= nil and guest.rarity == "rare" or nil,
		masteryUp = result.masteryUp,
		masteryReward = result.masteryReward,
		collection = result.collection,
		collectionReward = result.collectionReward,
		seconds = result.seconds,
		newBest = result.newBest,
		customer = CustomerService.customerName(player),
	})
	pushState(player)
	return true
end

local function onAct(player: Player, action: any, arg: any): (boolean, string?)
	if not actLimiter:allow(player) then
		return false, "slow_down"
	end
	local s = sessions[player]
	if not s or typeof(action) ~= "string" then
		return false, "bad_request"
	end
	local station = STATION_FOR[action]
	if station == nil then
		return false, "unknown_action"
	end
	-- Argument shape: strings for ids/levels, numbers for minigame quality, nil otherwise.
	if arg ~= nil and typeof(arg) ~= "string" and typeof(arg) ~= "number" then
		return false, "bad_arg"
	end
	if typeof(arg) == "string" and #arg > 40 then
		return false, "bad_arg"
	end
	-- Ownership + distance: you can only use stations in YOUR shop, while standing near them.
	if station ~= "" and not WorldService.nearStation(player, station, STATION_RANGE) then
		return false, "too_far"
	end
	if action == "serve" then
		local ok, err = handleServe(player)
		if ok then
			lastActive[player] = os.clock()
		end
		return ok, err
	end
	if action == "lab" then
		lastActive[player] = os.clock()
		local res = s:labTest()
		BobaAnalytics.event(player, "LabTest", 1, { result = res.kind })
		if res.discovered then
			PlayerDataService.markDirty(player)
			BobaAnalytics.event(player, "RecipeDiscovered", 1, { recipe = res.recipeId, via = "lab" })
			FxEvent:FireClient(player, "discovered", { recipeId = res.recipeId, coins = res.coins })
			refreshMenu(player)
			pushState(player)
		end
		-- Hidden recipes above your level stay unnamed.
		local r = res.recipeId and Recipes.ById[res.recipeId]
		if res.kind == "too_early" and r and r.hidden then
			res.recipeId = nil
		end
		FxEvent:FireClient(player, "lab", res)
		return true
	end
	local hadCup = s.drink.cup ~= nil
	local ok, err, discovered = s:act(action, arg, os.clock())
	if not ok then
		return false, err
	end
	lastActive[player] = os.clock()
	if action == "cup" and not hadCup then
		BobaAnalytics.funnel(player, 3, "FirstCup")
	elseif action == "seal" then
		BobaAnalytics.funnel(player, 4, "FirstSeal")
	end
	if discovered then
		PlayerDataService.markDirty(player)
		BobaAnalytics.event(player, "RecipeDiscovered", 1, { recipe = discovered })
		FxEvent:FireClient(player, "discovered", { recipeId = discovered, coins = Recipes.ById[discovered].discoveryReward })
		refreshMenu(player)
	end
	if action ~= "brewStart" and action ~= "shakeStart" then
		updateHeldCup(player)
	end
	pushState(player)
	return true
end

local function onShop(player: Player, kind: any, id: any): (boolean, string?)
	if not shopLimiter:allow(player) then
		return false, "slow_down"
	end
	local s = sessions[player]
	if not s or typeof(id) ~= "string" or #id > 40 then
		return false, "bad_request"
	end
	if kind == "menuOn" or kind == "menuOff" then
		local ok, err = s:setOnMenu(id, kind == "menuOn")
		if ok then
			PlayerDataService.markDirty(player)
			lastActive[player] = os.clock()
			refreshMenu(player)
			pushState(player)
		end
		return ok, err
	end
	local ok, err, how
	if kind == "upgrade" then
		ok, err = s:buyUpgrade(id)
	elseif kind == "recipe" then
		ok, err = s:learnRecipe(id)
	elseif kind == "theme" then
		ok, err, how = s:theme(id)
	elseif kind == "expand" then
		ok, err = s:expand()
	elseif kind == "hire" then
		ok, err = s:hire(id)
	else
		return false, "bad_request"
	end
	if ok then
		lastActive[player] = os.clock()
		PlayerDataService.markDirty(player)
		local data = PlayerDataService.get(player) :: any
		if how ~= "equipped" then
			BobaAnalytics.funnel(player, 6, "FirstPurchase")
		end
		local names = { upgrade = "UpgradeBought", recipe = "RecipeLearned", theme = "ThemeChanged", expand = "ShopExpanded", hire = "StaffHired" }
		BobaAnalytics.event(player, names[kind], if kind == "expand" then data.shopTier else 1, { id = id })
		refreshMenu(player)
		for _, hook in OrderService.shopHooks do
			hook(player, kind, id)
		end
		pushState(player)
	end
	return ok, err
end

local function onSettings(player: Player, settings: any)
	if not miscLimiter:allow(player) or typeof(settings) ~= "table" then
		return
	end
	local data = PlayerDataService.get(player)
	if not data then
		return
	end
	for _, k in { "music", "sfx", "ambience" } do
		local v = settings[k]
		if typeof(v) == "number" and v == v then
			data.settings[k] = math.clamp(v, 0, 1)
		end
	end
	if typeof(settings.reducedMotion) == "boolean" then
		data.settings.reducedMotion = settings.reducedMotion
	end
	PlayerDataService.markDirty(player)
end

local function onTutorial(player: Player, msg: any)
	if not miscLimiter:allow(player) then
		return
	end
	local data = PlayerDataService.get(player)
	if not data then
		return
	end
	if msg == "skip" then
		data.tutorial.done = true
		data.tutorial.step = 3
		BobaAnalytics.event(player, "TutorialSkipped", 1)
	elseif msg == "finish" and data.tutorial.step >= 2 then
		data.tutorial.done = true
		data.tutorial.step = 3
		BobaAnalytics.funnel(player, 7, "TutorialComplete")
	end
	PlayerDataService.markDirty(player)
	pushState(player)
end

-- ------------------------------------------------------------------ lifecycle
local function setupPlayer(player: Player)
	local data = PlayerDataService.get(player)
	if not data then
		return
	end
	local plot = WorldService.claim(player)
	if not plot then
		player:Kick("This village is full! Please join another server.")
		return
	end
	sessions[player] = ShopSession.new(deps, data)
	player:SetAttribute("BobaJoinedAt", os.clock())
	BobaAnalytics.funnel(player, 1, "Joined")
	refreshMenu(player)
	player.CharacterAdded:Connect(function(char)
		spawnAtShop(player, char)
	end)
	if player.Character then
		spawnAtShop(player, player.Character)
	end
	CustomerService.startFor(player, plot, sessions[player]:perk("patience"), sessions[player]:queueSize())
	for _, hook in OrderService.joinHooks do
		hook(player, plot, data)
	end
	pushState(player)
end

-- Called once a player's save is loaded and their shop is claimed (FurnitureService uses it).
OrderService.joinHooks = {} :: { (Player, any, any) -> () }
-- Called after an accepted serve with the ShopSession result (EventService counts rush drinks).
OrderService.serveHooks = {} :: { (Player, any) -> () }
-- The running café event for the client (EventService sets this).
OrderService.eventView = nil :: ((Player) -> any)?
-- Called after a successful Shop purchase (kind, id), e.g. EmployeeService on "hire" / "expand".
OrderService.shopHooks = {} :: { (Player, string, string) -> () }

function OrderService.Init()
	StateEvent = Net.event(Net.Events.State)
	FxEvent = Net.event(Net.Events.Fx)
end

function OrderService.Start()
	CustomerService.setHooks(onCustomerArrive, onCustomerLeave)
	CustomerService.levelFor = function(player: Player): number
		local data = PlayerDataService.get(player)
		return data and EconomyLogic.levelForXp(Economy, data.xp) or 1
	end
	table.insert(OrderService.guestHooks, function(player: Player, def: any, _byPlayer: boolean)
		journalServe(player, def)
	end)
	CustomerService.cupDesignFor = cupDesign
	CustomerService.remarkFor = function(player: Player): string?
		local cozy = cozyFor(player)
		return cozy and CozyLogic.remark(CozyConfig, cozy, math.random)
	end
	Net.func(Net.Functions.Act).OnServerInvoke = onAct
	Net.func(Net.Functions.Shop).OnServerInvoke = onShop
	Net.event(Net.Events.Settings).OnServerEvent:Connect(onSettings)
	Net.event(Net.Events.Tutorial).OnServerEvent:Connect(onTutorial)
	-- Clients ask for a state push once their UI is ready.
	Net.event(Net.Events.State).OnServerEvent:Connect(function(player)
		if miscLimiter:allow(player) then
			pushState(player)
		end
	end)
	PlayerDataService.onLoaded(setupPlayer)
	Players.PlayerRemoving:Connect(function(player)
		CustomerService.stopFor(player)
		WorldService.release(player)
		sessions[player] = nil
		lastActive[player] = nil
		actLimiter:forget(player)
		shopLimiter:forget(player)
		miscLimiter:forget(player)
	end)
end

function OrderService.getSession(player: Player)
	return sessions[player]
end

-- Something meaningful happened (decorating, buying, hiring, Recipe Lab...): refreshes the staff
-- activity window. Drink actions and serving refresh it automatically.
function OrderService.touch(player: Player)
	if sessions[player] then
		lastActive[player] = os.clock()
	end
end

-- Event modifiers for this player's café (EventService sets OrderService.modsFor). {} when none.
OrderService.modsFor = nil :: ((Player) -> { [string]: any })?
function OrderService.mods(player: Player): { [string]: any }
	return if OrderService.modsFor then OrderService.modsFor(player) else {}
end

-- A guest got their drink (by the player or Bao): journal / familiarity hook (JournalService).
OrderService.guestHooks = {} :: { (Player, any, boolean) -> () }
function OrderService.guestServed(player: Player, def: any, byPlayer: boolean)
	for _, hook in OrderService.guestHooks do
		hook(player, def, byPlayer)
	end
end

-- When the owner last did something meaningful (nil = not yet this session).
function OrderService.lastActive(player: Player): number?
	return lastActive[player]
end

function OrderService.fx(player: Player, kind: string, payload: any)
	FxEvent:FireClient(player, kind, payload)
end

function OrderService.pushState(player: Player)
	pushState(player)
end

-- Re-apply everything derived from saved data (menu board, shop look, line size) and push state.
-- Used by Studio test tools after they edit data directly.
function OrderService.refresh(player: Player)
	refreshMenu(player)
	updateHeldCup(player)
	pushState(player)
end

return OrderService
