--!strict
-- The drink-preparation UI that opens at each station. All results are sent to the server,
-- which validates them; the panel re-renders from the authoritative state it gets back.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ingredients = require(Shared.Config.Ingredients)
local Recipes = require(Shared.Config.Recipes)
local Economy = require(Shared.Config.Economy)
local EconomyLogic = require(Shared.Logic.EconomyLogic)
local Guide = require(Shared.Logic.Guide)
local DrinkLogic = require(Shared.Logic.DrinkLogic)
local DEPS = { Ingredients = Ingredients, Recipes = Recipes, Economy = Economy }

local Theme = require(script.Parent.Theme)
local Store = require(script.Parent.Store)
local AudioController = require(script.Parent.AudioController)
local CupPreview = require(script.Parent.CupPreview)

local StationPanel = {}

local TITLES = {
	Brewer = "🫖 Tea Brewer",
	Mixins = "🥛 Mix-in Fridge",
	Toppings = "⚫ Topping Bar",
	IceSugar = "🧊 Ice & Sweetness",
	ShakeSeal = "🍸 Shaker & Sealer",
}
local ERRORS: { [string]: string } = {
	locked = "That unlocks at a higher shop level!",
	too_far = "Walk a little closer to the station!",
	cup_full = "The cup is full! Take something out first.",
	need_cup = "Grab a cup at the Tea Brewer first!",
	already_sealed = "This drink is sealed. Serve it, or start over.",
	empty_cup = "Add some tea, milk or fruit first!",
	already_has_cup = "You already have a cup!",
	already_has_tea = "This cup already has tea.",
	slow_down = "Whoa, not so fast!",
	still_brewing = "Finish steeping the tea first!",
	network = "Connection hiccup. Try again!",
}

local panel: Frame
local leftCol: Frame
local rightCol: Frame
local content: Frame
local titleLabel: TextLabel
local orderLine: TextLabel
local preview: CupPreview.Preview
local trashBtn: TextButton
local current: string? = nil
local currentPart: BasePart? = nil
local busy = false -- a minigame is running; don't rebuild under the player's finger
local toastFn: (string, string?) -> () = function() end
local lastSnapshotKey = ""

-- Compact "bottom sheet" stations (Figma P3): smaller so the shop stays visible above it.
-- Every other station keeps the full 700x340 panel.
local FULL_SIZE = Vector2.new(700, 340)
local COMPACT_SIZE: { [string]: Vector2 } = { Brewer = Vector2.new(600, 224) }
local compact = false
StationPanel.FULL_SIZE = FULL_SIZE

local function actionError(err: string?)
	toastFn(ERRORS[err or ""] or "Hmm, that didn't work. Try again!", "Strawberry")
	AudioController.play("gentle_oops")
end

local function act(action: string, arg: any?): boolean
	local ok, err = Store.act(action, arg)
	if not ok then
		actionError(err)
	end
	return ok
end

local function state()
	return Store.state
end

local function orderRecipe()
	local s = state()
	return s and s.order and Recipes.ById[s.order.recipeId]
end

local function clearContent()
	for _, c in content:GetChildren() do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
end

local function section(text: string, order: number)
	local l = Theme.label(text, 18, Theme.Heading, Theme.C("BrownSugar"))
	l.LayoutOrder = order
	l.Parent = content
	return l
end

local function grid(order: number, cell: Vector2, rows: number?): ScrollingFrame
	local sf = Instance.new("ScrollingFrame")
	sf.BackgroundTransparency = 1
	sf.BorderSizePixel = 0
	sf.Size = UDim2.new(1, 0, 0, (cell.Y + 10) * (rows or 2) + 8)
	sf.AutomaticCanvasSize = Enum.AutomaticSize.Y
	sf.CanvasSize = UDim2.new()
	sf.ScrollBarThickness = 6
	sf.ScrollBarImageColor3 = Theme.C("BrownSugar")
	sf.LayoutOrder = order
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.fromOffset(cell.X, cell.Y)
	g.CellPadding = UDim2.fromOffset(10, 10)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.Parent = sf
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = sf
	sf.Parent = content
	return sf
end

local function tutorialActive(): boolean
	local s = state()
	return s ~= nil and s.tutorial ~= nil and not s.tutorial.done and ((s.stats and s.stats.served) or 0) == 0
end

-- One horizontally scrolling row of square tiles (compact panels).
local function tileRow(order: number, cell: Vector2): ScrollingFrame
	local sf = Instance.new("ScrollingFrame")
	sf.Name = "TileRow"
	sf.BackgroundTransparency = 1
	sf.BorderSizePixel = 0
	sf.Size = UDim2.new(1, 0, 0, cell.Y + 14)
	sf.AutomaticCanvasSize = Enum.AutomaticSize.X
	sf.CanvasSize = UDim2.new()
	sf.ScrollingDirection = Enum.ScrollingDirection.X
	sf.ScrollBarThickness = 4
	sf.ScrollBarImageColor3 = Theme.C("BrownSugar")
	sf.LayoutOrder = order
	local l = Theme.list(sf, true, 8)
	l.VerticalAlignment = Enum.VerticalAlignment.Top
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 10) -- room for the "Wants this!" badge
	pad.PaddingRight = UDim.new(0, 4)
	pad.Parent = sf
	sf.Parent = content
	return sf
end

-- Ingredient button: icon + name, with Order badge, in-cup state and locks (never color-only).
local function ingredientButton(parent: Instance, ing: any, inCup: boolean, wanted: boolean, onTap: () -> (), tile: boolean?): TextButton
	local level = state().level
	local locked = ing.unlockLevel > level
	local label = ing.icon .. "  " .. ing.name
	if tile then
		-- Small square tile: big icon over a short name (drops the word "Tea").
		local short = string.gsub(ing.name, " Tea$", "")
		label = if locked then "🔒\nLv " .. ing.unlockLevel else ing.icon .. "\n" .. short
	elseif locked then
		label = "🔒 " .. ing.name .. "\nLv " .. ing.unlockLevel
	elseif inCup then
		label = "✓ " .. ing.name .. "\n(tap to remove)"
	end
	local want = wanted and not inCup and not locked
	local b = Theme.button(label, if inCup then "Matcha" elseif locked then "Stone" elseif want then "Gold" else "Cream", if locked then nil else onTap)
	b.TextSize = 15
	b.Font = Theme.Bold
	if locked then
		b.TextColor3 = Theme.C("InkSoft")
	end
	if want then
		-- Kids pick by colour first: the wanted tile is gold with a named badge.
		Theme.badge(b, "Wants this!", "Gold", 86)
	elseif not inCup and not locked and tutorialActive() then
		-- First drink: everything the order doesn't need steps back (still tappable).
		b.BackgroundTransparency = 0.45
		b.TextTransparency = 0.4
	end
	b.Parent = parent
	return b
end

-- ------------------------------------------------------------------ stations
local function buildCups(order: number)
	section("Grab a cup", order)
	local g = grid(order + 1, if compact then Vector2.new(170, 58) else Vector2.new(170, 64), 1)
	local s = state()
	for _, id in { "cup_regular", "cup_large" } do
		local ing = Ingredients.ById[id]
		local wanted = s.order and s.order.cup == id
		ingredientButton(g, ing, false, wanted, function()
			if act("cup", id) then
				AudioController.play("cup_place")
			end
		end)
	end
end

local function steepMinigame(order: number)
	busy = true
	local s = state()
	local teaName = Ingredients.ById[s.drink.brewing].name
	section(if compact then "HOLD, then let go in the green!" else "Steep the " .. teaName .. "! Hold, then let go in the green zone.", order)
	-- Compact: meter and HOLD button side by side (one thumb, one glance).
	local holder: Instance = content
	if compact then
		local row = Instance.new("Frame")
		row.Name = "SteepRow"
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, -10, 0, 64)
		row.LayoutOrder = order + 1
		row.Parent = content
		holder = row
	end
	local bar = Instance.new("Frame")
	bar.Name = "SteepBar"
	bar.Size = if compact then UDim2.new(1, -186, 0, 38) else UDim2.new(1, -10, 0, 38)
	if compact then
		bar.AnchorPoint = Vector2.new(0, 0.5)
		bar.Position = UDim2.fromScale(0, 0.5)
	end
	bar.BackgroundColor3 = Theme.C("Cream")
	bar.LayoutOrder = order + 1
	Theme.corner(bar, 12)
	Theme.stroke(bar)
	bar.Parent = holder
	local bonus = EconomyLogic.totalEffect(Economy, s.upgrades or {}, "brewZone")
	local zoneW = 0.16 + bonus
	local zoneStart = 0.52 + math.random() * (0.3 - zoneW)
	local zone = Instance.new("Frame")
	zone.Size = UDim2.fromScale(zoneW, 1)
	zone.Position = UDim2.fromScale(zoneStart, 0)
	zone.BackgroundColor3 = Theme.C("Matcha")
	Theme.corner(zone, 12)
	zone.Parent = bar
	local zl = Theme.label("PERFECT", 12, Theme.Bold, Theme.C("Ink"), { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
	zl.Parent = zone
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Theme.C(Ingredients.ById[s.drink.brewing].color)
	fill.BackgroundTransparency = 0.25
	Theme.corner(fill, 12)
	fill.ZIndex = 2
	fill.Parent = bar

	local started = os.clock()
	local amount = 0
	local holding = false
	local done = false
	local conn: RBXScriptConnection? = nil
	local btn: TextButton

	local function finish()
		if done then
			return
		end
		done = true
		holding = false
		if conn then
			conn:Disconnect()
		end
		local center = zoneStart + zoneW / 2
		local dist = math.abs(amount - center)
		local q = if dist <= zoneW / 2 then 1 - 0.2 * (dist / (zoneW / 2)) else math.max(0.2, 0.8 - (dist - zoneW / 2) * 3)
		local msg = if q >= 0.95 then "Perfect steep! ✨"
			elseif q >= 0.8 then "Lovely tea!"
			elseif q >= 0.5 then (if amount < center then "A little light, still tasty!" else "A little strong, still tasty!")
			else "Over-steeped... it's okay!"
		btn.Text = msg
		-- Server requires a minimum brew time; wait out any remainder.
		local remain = Economy.MinBrewSeconds + 0.05 - (os.clock() - started)
		if remain > 0 then
			task.wait(remain)
		end
		if act("brewFinish", q) then
			AudioController.play(if q >= 0.95 then "perfect" else "pour")
			if q >= 0.95 then
				preview:sparkle()
			end
		end
		task.wait(0.6)
		busy = false
		StationPanel.render(true)
	end

	if compact then
		btn = Theme.button("HOLD 🫖", "Strawberry", nil, { Name = "HoldButton", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(176, 64) })
		btn.TextSize = 26
		btn.TextWrapped = true
		btn.Parent = holder
	else
		btn = Theme.button("Hold to steep 🫖", "Strawberry", nil, { Name = "HoldButton", Size = UDim2.new(1, -10, 0, 60), LayoutOrder = order + 2 })
		btn.Parent = content
	end
	btn.MouseButton1Down:Connect(function()
		if done or holding then
			return
		end
		holding = true
		AudioController.play("kettle_bubble")
		btn.Text = if compact then "Let go in green!" else "Steeping... let go in the green!"
		conn = RunService.RenderStepped:Connect(function(dt)
			if not holding then
				return
			end
			amount = math.min(1, amount + dt * 0.42)
			fill.Size = UDim2.fromScale(amount, 1)
			if amount >= 1 then
				task.spawn(finish)
			end
		end)
	end)
	local function release()
		if holding then
			task.spawn(finish)
		end
	end
	btn.MouseButton1Up:Connect(release)
	btn.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			release()
		end
	end)
end

local function buildBrewer()
	local s = state()
	local d = s.drink
	local recipe = orderRecipe()
	if not d.cup then
		buildCups(1)
		return
	end
	if d.brewing then
		steepMinigame(1)
		return
	end
	if d.tea then
		section("✓ " .. Ingredients.ById[d.tea].name .. " is brewed!", 1)
		local hint = Theme.label("Next: add milk or fruit at the Mix-in Fridge.", 16, Theme.Body, Theme.C("InkSoft"))
		hint.LayoutOrder = 2
		hint.Parent = content
		return
	end
	if recipe and not recipe.tea then
		local l = Theme.label(if compact then "No tea in this order! Go to the Mix-in Fridge." else "This order has no tea! Head to the Mix-in Fridge. (You can still brew to experiment.)", 16, Theme.Body, Theme.C("BrownSugar"))
		l.Name = "NoTea"
		l.LayoutOrder = 0
		l.Parent = content
	end
	section("Choose a tea", 1)
	local g: Instance = if compact then tileRow(2, Vector2.new(92, 74)) else grid(2, Vector2.new(150, 60), 2)
	for i, ing in Ingredients.List do
		if ing.category == "tea" then
			local wanted = recipe ~= nil and recipe.tea == ing.id
			local b = ingredientButton(g, ing, false, wanted, function()
				if act("brewStart", ing.id) then
					AudioController.play("pour")
				end
			end, compact)
			if compact then
				b.Size = UDim2.fromOffset(92, 74)
				b.TextSize = 15
			end
			b.LayoutOrder = (if wanted then 0 elseif ing.unlockLevel > s.level then 200 else 100) + i
		end
	end
end

local function buildPicker(category: string, field: string, title: string, sfx: string, verb: string)
	local s = state()
	local d = s.drink
	local recipe = orderRecipe()
	section(title, 1)
	local g = grid(2, Vector2.new(150, 60), 3)
	local i = 0
	for _, ing in Ingredients.List do
		if ing.category == category then
			i += 1
			local inCup = table.find(d[field], ing.id) ~= nil
			local wanted = recipe ~= nil and table.find(recipe[field], ing.id) ~= nil
			local b = ingredientButton(g, ing, inCup, wanted, function()
				if inCup then
					if act("remove", ing.id) then
						AudioController.play("ui_click")
					end
				elseif act(verb, ing.id) then
					AudioController.ingredient(ing)
				end
			end)
			-- Order-wanted and unlocked first, locked last.
			b.LayoutOrder = (if wanted then 0 elseif ing.unlockLevel > s.level then 200 else 100) + i
		end
	end
end

local function segmented(order: number, title: string, levels: { string }, names: { [string]: string }, selected: string?, wanted: string?, onPick: (string) -> ())
	section(title, order)
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 62)
	row.LayoutOrder = order + 1
	Theme.list(row, true, 8)
	for i, lv in levels do
		local isSel = selected == lv
		local b = Theme.button((if isSel then "✓ " else "") .. names[lv], if isSel then "Matcha" else "Cream", function()
			onPick(lv)
		end, { Size = UDim2.new(0.25, -8, 0, 52), LayoutOrder = i })
		b.TextSize = 15
		b.Font = Theme.Bold
		if wanted == lv and not isSel then
			Theme.badge(b, "Order", "Gold")
		end
		b.Parent = row
	end
	row.Parent = content
end

local function buildIceSugar()
	local s = state()
	local d = s.drink
	segmented(1, "Ice", Ingredients.IceLevels, Ingredients.IceNames, d.ice, s.order and s.order.ice, function(lv)
		if act("ice", lv) then
			AudioController.play("ice_rattle")
		end
	end)
	segmented(3, "Sweetness", Ingredients.SweetLevels, Ingredients.SweetNames, d.sweet, s.order and s.order.sweet, function(lv)
		if act("sweet", lv) then
			AudioController.play("pour")
		end
	end)
end

local function shakeMinigame(order: number)
	local s = state()
	section("Tap SHAKE when the heart is in the pink zone! (3 shakes)", order)
	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(1, -10, 0, 38)
	bar.BackgroundColor3 = Theme.C("Cream")
	bar.LayoutOrder = order + 1
	Theme.corner(bar, 12)
	Theme.stroke(bar)
	bar.Parent = content
	local zoneW = 0.22 + EconomyLogic.totalEffect(Economy, s.upgrades or {}, "shakeZone")
	local zone = Instance.new("Frame")
	zone.Size = UDim2.fromScale(zoneW, 1)
	zone.Position = UDim2.fromScale(0.5 - zoneW / 2, 0)
	zone.BackgroundColor3 = Theme.C("Strawberry")
	Theme.corner(zone, 12)
	zone.Parent = bar
	local marker = Theme.label("♥", 30, Theme.Bold, Theme.C("BrownSugar"), {
		Size = UDim2.fromOffset(30, 38),
		AnchorPoint = Vector2.new(0.5, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})
	marker.Parent = bar

	local t0 = os.clock()
	local pos = 0.5
	local conn = RunService.RenderStepped:Connect(function()
		pos = 0.5 + 0.47 * math.sin((os.clock() - t0) * 3.4)
		marker.Position = UDim2.fromScale(pos, 0)
	end)
	local taps: { number } = {}
	local shakeStarted: number? = nil
	local finished = false
	local btn: TextButton
	btn = Theme.button("SHAKE! (0/3) 🍸", "Taro", function()
		if finished then
			return
		end
		busy = true
		if shakeStarted == nil then
			shakeStarted = os.clock()
			task.spawn(act, "shakeStart")
		end
		local dist = math.abs(pos - 0.5)
		local score = if dist <= zoneW / 2 then 1 elseif dist <= zoneW / 2 + 0.12 then 0.65 else 0.3
		table.insert(taps, score)
		AudioController.play("shake")
		preview:shake(0.35)
		btn.Text = (if score == 1 then "Great! " elseif score > 0.5 then "Good! " else "Oops! ") .. "(" .. #taps .. "/3)"
		if #taps >= 3 then
			finished = true
			conn:Disconnect()
			local sum = 0
			for _, v in taps do
				sum += v
			end
			local q = sum / #taps
			task.spawn(function()
				local remain = Economy.MinShakeSeconds + 0.05 - (os.clock() - (shakeStarted :: number))
				if remain > 0 then
					task.wait(remain)
				end
				if act("shakeFinish", q) then
					if q >= 0.95 then
						preview:sparkle()
						AudioController.play("perfect")
					end
				end
				busy = false
				StationPanel.render(true)
			end)
		end
	end, { Size = UDim2.new(1, -10, 0, 60), LayoutOrder = order + 2 })
	btn.Parent = content
	panel.Destroying:Once(function()
		conn:Disconnect()
	end)
	btn.Destroying:Once(function()
		if not finished then
			conn:Disconnect()
			busy = false
		end
	end)
end

-- Recipe Lab: ask what this drink is (never uses it up). Hidden during the tutorial.
local function labButton(order: number)
	local d = state().drink
	if tutorialActive() or not (d.tea or #d.addins > 0) then
		return
	end
	local b = Theme.button("🧪 Test in Recipe Lab", "Taro", function()
		if not busy then
			act("lab")
		end
	end, { Name = "LabButton", Size = UDim2.new(1, -10, 0, 46), LayoutOrder = order })
	b.TextSize = 17
	b.Parent = content
end

local function buildShakeSeal()
	local d = state().drink
	if d.sealed then
		section("✓ Sealed and ready!", 1)
		local l = Theme.label("Bring it to the counter and serve your customer. 🛎️", 16, Theme.Body, Theme.C("InkSoft"))
		l.LayoutOrder = 2
		l.Parent = content
		labButton(3)
		return
	end
	if not d.shaken then
		shakeMinigame(1)
		local skip = Theme.label("(You can seal without shaking, but it won't be as smooth.)", 13, Theme.Body, Theme.C("InkSoft"))
		skip.LayoutOrder = 9
		skip.Parent = content
	else
		section("✓ Shaken! Now seal the cup.", 1)
	end
	local seal = Theme.button("Seal it! 🔒", if d.shaken then "Strawberry" else "Cream", function()
		if busy then
			return
		end
		if act("seal") then
			AudioController.play("seal_click")
			task.delay(0.5, function()
				AudioController.play("straw_pop")
			end)
		end
	end, { Size = UDim2.new(1, -10, 0, 54), LayoutOrder = 10 })
	seal.Parent = content
	labButton(11)
end

-- ------------------------------------------------------------------ render & lifecycle
local function updateHeader()
	local s = state()
	local r = orderRecipe()
	if s and s.order and r and compact then
		orderLine.Text = string.format("For %s: %s · %s", s.order.customer or "your customer", r.name, if s.order.cup == "cup_large" then "LARGE cup" else "Regular cup")
	elseif s and s.order and r then
		orderLine.Text = string.format("For %s: %s · %s · %s · %s", s.order.customer or "your customer", r.name,
			if s.order.cup == "cup_large" then "LARGE cup" else "Regular cup", Ingredients.IceNames[s.order.ice], Ingredients.SweetNames[s.order.sweet])
	else
		orderLine.Text = "No order right now: experiment freely! Secret recipes are out there... 🔍"
	end
	trashBtn.Visible = s ~= nil and s.drink.cup ~= nil and not compact
end

-- Resize the panel and its columns for the station being opened.
local function applySize(station: string)
	compact = COMPACT_SIZE[station] ~= nil
	local size = COMPACT_SIZE[station] or FULL_SIZE
	panel.Size = UDim2.fromOffset(size.X, size.Y)
	local leftW = if compact then 104 else 210
	leftCol.Size = UDim2.new(0, leftW, 1, 0)
	preview.frame.Size = if compact then UDim2.fromScale(1, 1) else UDim2.new(1, 0, 1, -62)
	rightCol.Position = UDim2.fromOffset(leftW + 12, 0)
	rightCol.Size = UDim2.new(1, -(leftW + 12), 1, 0)
	titleLabel.TextSize = if compact then 22 else 26
	orderLine.Position = UDim2.fromOffset(0, if compact then 28 else 34)
	orderLine.Size = UDim2.new(1, if compact then -56 else 0, 0, if compact then 18 else 34)
	orderLine.TextTruncate = if compact then Enum.TextTruncate.AtEnd else Enum.TextTruncate.None
	local top = if compact then 50 else 72
	content.Position = UDim2.fromOffset(0, top)
	content.Size = UDim2.new(1, 0, 1, -top)
end

function StationPanel.render(force: boolean?)
	if not current or not state() then
		return
	end
	local s = state()
	local snapKey = game:GetService("HttpService"):JSONEncode(s.drink)
	local matched = if s.drink.tea or #s.drink.addins > 0 then DrinkLogic.matchRecipe(DEPS, s.drink :: any) else nil
	local match = matched and matched.id
	if snapKey ~= lastSnapshotKey then
		preview:set(s.drink, match, lastSnapshotKey ~= "")
		lastSnapshotKey = snapKey
	end
	updateHeader()
	if busy and not force then
		return
	end
	clearContent()
	if current == "Brewer" then
		buildBrewer()
	elseif current == "Mixins" then
		buildPicker("addin", "addins", "Add milk, fruit & flavors (tap again to remove)", "pour", "addin")
	elseif current == "Toppings" then
		buildPicker("topping", "toppings", "Scoop toppings (tap again to remove)", "pearls_drop", "topping")
	elseif current == "IceSugar" then
		buildIceSugar()
	elseif current == "ShakeSeal" then
		buildShakeSeal()
	end
	local nextSt = Guide.nextStation(orderRecipe(), s.order, s.drink)
	-- The compact sheet has no room for both hints; "No tea" already says where to go.
	local saidNext = compact and content:FindFirstChild("NoTea") ~= nil
	if nextSt and nextSt ~= current and not busy and not saidNext then
		local names = { Brewer = "Tea Brewer", Mixins = "Mix-in Fridge", Toppings = "Topping Bar", IceSugar = "Ice & Sugar", ShakeSeal = "Shaker & Sealer", Counter = "Counter" }
		local n = Theme.label("Next stop: " .. names[nextSt] .. " →", 16, Theme.Heading, Theme.C("BrownSugar"))
		n.LayoutOrder = 50
		n.Parent = content
	end
end

function StationPanel.open(station: string, part: BasePart)
	if not TITLES[station] then
		return
	end
	current = station
	currentPart = part
	busy = false
	applySize(station)
	titleLabel.Text = TITLES[station]
	panel.Visible = true
	Theme.pop(panel)
	AudioController.play("ui_open")
	StationPanel.render(true)
end

function StationPanel.close()
	current = nil
	currentPart = nil
	busy = false
	panel.Visible = false
end

function StationPanel.isOpen(): boolean
	return current ~= nil
end

function StationPanel.init(root: Instance, toast: (string, string?) -> ())
	toastFn = toast
	panel = Theme.panel({
		Name = "StationPanel",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.fromOffset(700, 340),
		Visible = false,
		ZIndex = 5,
	})
	Theme.pad(panel, 12)
	local left = Instance.new("Frame")
	left.Name = "Left"
	leftCol = left
	left.BackgroundTransparency = 1
	left.Size = UDim2.new(0, 210, 1, 0)
	left.Parent = panel
	preview = CupPreview.new(left, UDim2.new(1, 0, 1, -62))
	trashBtn = Theme.button("🗑 Start over", "Cream", nil, { Size = UDim2.new(1, 0, 0, 52), Position = UDim2.new(0, 0, 1, -52) })
	trashBtn.TextSize = 16
	local armed = false
	trashBtn.Activated:Connect(function()
		if not armed then
			armed = true
			trashBtn.Text = "Tap again to toss"
			trashBtn.BackgroundColor3 = Theme.C("Strawberry")
			task.delay(2.5, function()
				armed = false
				trashBtn.Text = "🗑 Start over"
				trashBtn.BackgroundColor3 = Theme.C("Cream")
			end)
			return
		end
		armed = false
		busy = false
		trashBtn.Text = "🗑 Start over"
		trashBtn.BackgroundColor3 = Theme.C("Cream")
		act("trash")
	end)
	trashBtn.Parent = left

	local right = Instance.new("Frame")
	right.Name = "Right"
	rightCol = right
	right.BackgroundTransparency = 1
	right.Position = UDim2.fromOffset(222, 0)
	right.Size = UDim2.new(1, -222, 1, 0)
	right.Parent = panel
	titleLabel = Theme.label("", 26, Theme.Heading, Theme.C("Ink"), { Size = UDim2.new(1, -60, 0, 32) })
	titleLabel.Parent = right
	orderLine = Theme.label("", 14, Theme.Bold, Theme.C("BrownSugar"), { Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 34), TextYAlignment = Enum.TextYAlignment.Top })
	orderLine.Parent = right
	local close = Theme.button("✕", "Strawberry", StationPanel.close, { Size = UDim2.fromOffset(48, 48), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, -4) })
	close.Parent = right
	content = Instance.new("Frame")
	content.BackgroundTransparency = 1
	content.Position = UDim2.fromOffset(0, 72)
	content.Size = UDim2.new(1, 0, 1, -72)
	local layout = Theme.list(content, false, 6)
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	content.Parent = right
	panel.Parent = root
	applySize("Mixins")

	Store.onChange(function()
		StationPanel.render()
	end)
	-- Auto-close when the player walks away from the station.
	task.spawn(function()
		while true do
			task.wait(0.3)
			if current and currentPart and not busy then
				local char = Players.LocalPlayer.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hrp and (hrp.Position - currentPart.Position).Magnitude > 16 then
					StationPanel.close()
				end
			end
		end
	end)
	local _ = TweenService
end

return StationPanel
