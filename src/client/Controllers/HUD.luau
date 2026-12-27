--!strict
-- Main HUD: responsive root, coins/level/reputation, live order checklist, menu buttons,
-- toasts, the serve-result card, and the tutorial coach (teaches through play, skippable).
-- Layout avoids the Roblox top bar (CoreUISafeInsets), chat (top-left) and the mobile
-- thumbstick (bottom-left) / jump button (bottom-right).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ingredients = require(Shared.Config.Ingredients)
local Recipes = require(Shared.Config.Recipes)
local Furniture = require(Shared.Config.Furniture)
local Economy = require(Shared.Config.Economy)
local Guide = require(Shared.Logic.Guide)

local Theme = require(script.Parent.Theme)
local Store = require(script.Parent.Store)
local AudioController = require(script.Parent.AudioController)
local CupPreview = require(script.Parent.CupPreview)
local Cups = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.Cups)

local HUD = {}
HUD.root = nil :: Frame?
HUD.scale = 1
HUD.designSize = nil :: Vector2?

local gui: ScreenGui
local root: Frame
local coinLabel: TextLabel
local levelLabel: TextLabel
local levelFill: Frame
local repLabel: TextLabel
local orderCard: Frame
local orderBody: Frame
local toastHolder: Frame
local resultCard: Frame
local coach: Frame
local coachText: TextLabel
local coachButtons: Frame
local coachSub: TextLabel
local welcome: Frame
local welcomeDone = false
local resultDim: Frame
local resultOpen = false
local upgradesButton: TextButton? = nil
local upgradesFill: Frame? = nil
local menuButtons: Frame
local lastCoins: number? = nil
local hideOrderCard = false
local hideWaiting = false
local updateGoal: (any) -> ()
local stationOpen = false
local decorOpen = false -- café decorating: the decor bar takes the coach's corner
HUD.decorSlot = { x = 12, y = 10, scale = 1 }
HUD.onLayout = nil :: (() -> ())?
local coachWanted = false
local maxOrderRows = 20
local orderBudget = 1000 -- px left under the card header (set by layout())
local STRIP_CELL = 30
local ORDER_W = 270
local compactOrder = false
local statsFrame: Frame
local lastState: any = nil

local STATION_NAMES = { Brewer = "Tea Brewer", Mixins = "Mix-in Fridge", Toppings = "Topping Bar", IceSugar = "Ice & Sugar station", ShakeSeal = "Shaker & Sealer", Counter = "Counter" }

-- ------------------------------------------------------------------ helpers
local function pill(parent: Instance, text: string, color: string, width: number, order: number): TextLabel
	local f = Theme.panel({ Size = UDim2.fromOffset(width, 46), BackgroundColor3 = Theme.C(color), LayoutOrder = order })
	local l = Theme.label(text, 22, Theme.Heading, Theme.C("Ink"), { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
	l.Parent = f
	f.Parent = parent
	return l
end

function HUD.toast(text: string, color: string?)
	local f = Theme.panel({ Size = UDim2.fromOffset(420, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme.C(color or "CreamLight") })
	Theme.pad(f, 10)
	local l = Theme.label(text, 18, Theme.Bold, Theme.C("Ink"), { AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.fromScale(1, 0), TextXAlignment = Enum.TextXAlignment.Center })
	l.Parent = f
	f.Parent = toastHolder
	Theme.pop(f)
	task.delay(3.2, function()
		local t = TweenService:Create(f, TweenInfo.new(0.3), { BackgroundTransparency = 1 })
		TweenService:Create(l, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
		local stroke = f:FindFirstChildOfClass("UIStroke")
		if stroke then
			TweenService:Create(stroke, TweenInfo.new(0.3), { Transparency = 1 }):Play()
		end
		t:Play()
		t.Completed:Wait()
		f:Destroy()
	end)
end

-- 🔒 means "locked" everywhere else in the game, so the seal step is the finished drink 🧋.
local STEP_ICONS = { cup = "🥤", ice = "🧊", sweet = "🍯", shake = "🌀", seal = "🧋" }
local function itemIcon(kind: string, id: string): string
	if STEP_ICONS[kind] then
		return STEP_ICONS[kind]
	end
	local ing = Ingredients.ById[id]
	return if ing then ing.icon else "•"
end
HUD.itemIcon = itemIcon

local function itemName(kind: string, id: string): string
	if kind == "cup" then
		return if id == "cup_large" then "LARGE cup" else "Regular cup"
	elseif kind == "ice" then
		return Ingredients.IceNames[id]
	elseif kind == "sweet" then
		return Ingredients.SweetNames[id]
	elseif kind == "shake" then
		return "Shake it"
	elseif kind == "seal" then
		return "Seal it"
	end
	local ing = Ingredients.ById[id]
	return ing.icon .. " " .. ing.name
end

-- ------------------------------------------------------------------ order card
local function renderOrder(state: any)
	for _, c in orderBody:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local order = state.order
	if not order then
		local l = Theme.label("☕ Waiting for a customer...\nTry mixing new combos while you wait!", 16, Theme.Body, Theme.C("InkSoft"), { AutomaticSize = Enum.AutomaticSize.Y })
		l.Parent = orderBody
		return
	end
	local recipe = Recipes.ById[order.recipeId]
	local isSpecial = state.special ~= nil and state.special == order.recipeId and (state.stats and (state.stats.served or 0) > 0)
	if not compactOrder then
		Theme.label((order.customer or "Your customer") .. " wants" .. (if isSpecial then "  ·  ⭐ today's special" else ""), 14, Theme.Bold,
			Theme.C(if isSpecial then "BrownSugar" else "InkSoft"), { Name = "Wants", TextTruncate = Enum.TextTruncate.AtEnd }).Parent = orderBody
	end
	Theme.label((if isSpecial then "⭐ " else "") .. recipe.name, 24, Theme.Heading, Theme.C("Ink"), { Name = "RecipeName", TextTruncate = Enum.TextTruncate.AtEnd }).Parent = orderBody
	local checks = Guide.checklist(recipe, order, state.drink)
	local extras = Guide.extras(recipe, state.drink)
	-- Icon strip: one bubble per step (green ✓ done, gold = now, cream = later). Wraps into
	-- a second row only for very long recipes, instead of up to 10 text lines.
	local nowIndex = nil
	for i, c in checks do
		if not c.done then
			nowIndex = i
			break
		end
	end
	-- Shrink bubbles (down to 26px) to keep the strip on one row; wrap only if still too long.
	local inner = ORDER_W - 24
	local gap = 3
	local cell = math.min(STRIP_CELL, math.floor((inner - (#checks - 1) * gap) / #checks))
	local perRow = #checks
	if cell < 26 then
		cell, gap = STRIP_CELL, 4
		perRow = math.floor((inner + gap) / (cell + gap))
	end
	local rows = math.ceil(#checks / perRow)
	local strip = Instance.new("Frame")
	strip.Name = "Steps"
	strip.BackgroundTransparency = 1
	strip.Size = UDim2.new(1, 0, 0, rows * (cell + gap) - gap)
	strip.LayoutOrder = 5
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(cell, cell)
	grid.CellPadding = UDim2.fromOffset(gap, gap)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = strip
	for i, c in checks do
		local isNow = i == nowIndex
		local b = Theme.label(if c.done then "✓" else itemIcon(c.kind, c.id), if c.done then 18 else 17, Theme.Heading,
			Theme.C(if c.done then "CreamLight" else "Ink"), { Name = "Step" .. i, LayoutOrder = i, TextXAlignment = Enum.TextXAlignment.Center })
		b.BackgroundTransparency = 0
		b.BackgroundColor3 = Theme.C(if c.done then "Good" elseif isNow then "Gold" else "CreamLight")
		Theme.corner(b, cell // 2)
		Theme.stroke(b, Theme.C(if isNow then "BrownSugar" elseif c.done then "Good" else "Stone"), if isNow then 2.5 else 1.5)
		b.Parent = strip
	end
	strip.Parent = orderBody
	-- Short phones: the "Now:" line goes first so a wrong extra (more useful) still fits.
	local budget = orderBudget - (rows * (cell + gap) - gap) - 2
	local showNow = nowIndex ~= nil and budget >= 24 + (if #extras > 0 then 24 else 0)
	if showNow then
		budget -= 24
	end
	if nowIndex and showNow then
		local c = checks[nowIndex]
		Theme.label("Now: " .. itemName(c.kind, c.id), 16, Theme.Bold, Theme.C("BrownSugar"),
			{ Name = "NowLine", Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 6, TextTruncate = Enum.TextTruncate.AtEnd }).Parent = orderBody
	end
	-- Extras get whatever 24px lines are left (at least one, the summary).
	local extraLines = math.min(#extras, math.max(1, math.floor(budget / 24)))
	-- If the extras don't all fit, the last line summarises the rest.
	local named = if #extras > extraLines then extraLines - 1 else #extras
	for i = 1, extraLines do
		local text = if i <= named
			then "✕  Extra: " .. Ingredients.ById[extras[i]].name
			else "✕  " .. (#extras - named) .. (if named > 0 then " more extras" else " extras not in this order")
		local l = Theme.label(text, 15, Theme.Bold, Theme.C("Warn"),
			{ Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 99 + i, TextTruncate = Enum.TextTruncate.AtEnd })
		l.Parent = orderBody
	end
end

-- ------------------------------------------------------------------ coach / tutorial
local coachSuppressed = false
-- The coach yields to bigger moments: the welcome banner and the serve-result card.
local function applyCoachVisible()
	coach.Visible = coachWanted and not coachSuppressed and not decorOpen and not resultOpen and not (welcome and welcome.Visible)
end

-- One short line (+ an optional small sub line), like the Figma "CoachChip".
local function setCoach(text: string?, sub: string?, buttons: { { any } }?)
	coachWanted = text ~= nil
	coachText.Text = text or ""
	coachSub.Text = sub or ""
	coachSub.Visible = sub ~= nil
	for _, c in coachButtons:GetChildren() do
		if c:IsA("TextButton") then
			c:Destroy()
		end
	end
	for _, b in buttons or {} do
		local btn = Theme.button(b[1], b[2], b[3], { Size = UDim2.fromOffset(150, 44) })
		btn.TextSize = 16
		btn.Parent = coachButtons
	end
	coachButtons.Visible = buttons ~= nil and #buttons > 0
	applyCoachVisible()
end

-- First-drink coaching: one short line per step, plus "Step N of M" from the order checklist.
function HUD.coachLine(state: any): (string?, string?)
	local tut = state.tutorial
	if tut.done then
		return nil, nil
	end
	if tut.step >= 2 then
		return "Yay, your first drink! 🎉", "Save coins for your first 🛠 Upgrade"
	end
	local order = state.order
	if not order then
		return "Your first customer is on the way!", "This stand is all yours ☕"
	end
	local recipe = Recipes.ById[order.recipeId]
	local d = state.drink
	local checks = Guide.checklist(recipe, order, d)
	local stepN = #checks
	for i, c in checks do
		if not c.done then
			stepN = i
			break
		end
	end
	local sub = "Step " .. stepN .. " of " .. #checks
	local nextSt = Guide.nextStation(recipe, order, d)
	local function firstMissing(field: string, list: { string }): string
		for _, id in recipe[field] do
			if not table.find(list, id) then
				return Ingredients.ById[id].name
			end
		end
		return "it"
	end
	if nextSt == "Brewer" and not d.cup then
		return "Grab a cup at the Tea Brewer!", sub
	elseif nextSt == "Brewer" then
		return if d.brewing then "HOLD, let go in the green!" else "Pick " .. Ingredients.ById[recipe.tea].name .. ", then HOLD!", sub
	elseif nextSt == "Mixins" then
		return "Add " .. firstMissing("addins", d.addins) .. " at the Mix-in Fridge!", sub
	elseif nextSt == "Toppings" then
		return "Scoop " .. firstMissing("toppings", d.toppings) .. " at the Topping Bar!", sub
	elseif nextSt == "IceSugar" then
		return "Pick ice & sugar at the Ice station!", sub
	elseif nextSt == "ShakeSeal" then
		return if d.shaken then "Now tap Seal it! 🔒" else "Shake it, then seal it!", sub
	elseif nextSt == "Counter" then
		return "Serve it at the Counter! 🛎️", sub
	end
	return nil, nil
end

-- Café event banner (rush hour) in the coach slot: only after the tutorial, when the coach is free.
local eventAt = 0 -- os.clock() when the last state (with event.left) arrived
local coachMascot: TextLabel
local coachStrokeRef: UIStroke
function HUD.eventLine(ev: any, elapsed: number): (string, string)
	local left = math.max(0, math.ceil((ev.left or 0) - elapsed))
	local line = string.format("%s %s! %d:%02d left", ev.icon or "⚡", ev.name or "Rush Hour", left // 60, left % 60)
	local sub = "More guests are coming"
	if (ev.coinBonus or 0) > 0 then
		sub = "+" .. math.floor(ev.coinBonus * 100 + 0.5) .. "% coins on every drink · " .. sub:lower()
	end
	if (ev.served or 0) > 0 then
		sub ..= " · " .. ev.served .. " served"
	end
	return line, sub
end

local function renderCoach(state: any)
	local ev = state.tutorial.done and state.event or nil
	if coachMascot then
		coachMascot.Text = if ev then (ev.icon or "⚡") else "🐱"
		coachMascot.BackgroundColor3 = Theme.C(if ev then (ev.color or "Gold") else "Strawberry")
		coachStrokeRef.Color = Theme.C(if ev then (ev.color or "Gold") else "Strawberry")
	end
	if ev then
		local line, sub = HUD.eventLine(ev, os.clock() - eventAt)
		setCoach(line, sub, nil)
		return
	end
	local line, sub = HUD.coachLine(state)
	if line and state.tutorial.step >= 2 then
		setCoach(line, sub, {
			{ "Got it!", "Matcha", function()
				Store.tutorial("finish")
			end },
		})
	else
		setCoach(line, sub, nil)
	end
end

-- ------------------------------------------------------------------ welcome banner
-- Seconds 0-3 of a brand-new player: one big "this stand is yours" moment, nothing else.
local function maybeWelcome(state: any)
	if welcomeDone then
		return
	end
	welcomeDone = true
	if state.tutorial.done or ((state.stats and state.stats.served) or 0) > 0 or stationOpen then
		return
	end
	local shopName = Players.LocalPlayer.DisplayName .. "'s Boba"
	local title = welcome:FindFirstChild("Title") :: TextLabel
	title.Text = shopName .. " ☕"
	welcome.Visible = true
	Theme.pop(welcome)
	AudioController.play("recipe_discovered")
	applyCoachVisible()
	local token = os.clock()
	welcome:SetAttribute("Token", token)
	task.delay(3, function()
		if welcome:GetAttribute("Token") == token then
			welcome.Visible = false
			applyCoachVisible()
		end
	end)
end

-- ------------------------------------------------------------------ celebration juice
local CONFETTI_COLORS = { "Strawberry", "Matcha", "Taro", "Gold", "Sky", "Blossom" }

-- Coins hop from the result card into the 🪙 pill, which pops when they land.
function HUD.flyCoins(amount: number)
	if Theme.reducedMotion or amount <= 0 then
		return
	end
	local size = HUD.designSize or Vector2.new(1000, 420)
	local from = Vector2.new(size.X / 2, size.Y * 0.36)
	local to = Vector2.new(size.X - 12 - 65, 33) -- centre of the coin pill (rightmost stat)
	local n = math.clamp(math.floor(amount / 4), 3, 9)
	for i = 1, n do
		task.delay(0.25 + i * 0.07, function()
			local c = Theme.label("🪙", 28, Theme.Heading, Theme.C("Gold"), { Name = "FlyingCoin", AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromOffset(34, 34), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 30 })
			c.Position = UDim2.fromOffset(from.X + (math.random() - 0.5) * 120, from.Y + (math.random() - 0.5) * 50)
			c.Parent = root
			local t = TweenService:Create(c, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromOffset(to.X, to.Y) })
			t:Play()
			task.delay(0.56, function()
				c:Destroy()
				Theme.pop(coinLabel.Parent :: GuiObject)
			end)
		end)
	end
end

-- Paper confetti falls from the top for big moments (first drink, perfect cups).
function HUD.confetti(pieces: number?)
	if Theme.reducedMotion then
		return
	end
	local size = HUD.designSize or Vector2.new(1000, 420)
	for i = 1, pieces or 28 do
		local f = Instance.new("Frame")
		f.Name = "Confetti"
		f.BorderSizePixel = 0
		f.BackgroundColor3 = Theme.C(CONFETTI_COLORS[(i % #CONFETTI_COLORS) + 1])
		f.Size = UDim2.fromOffset(math.random(8, 14), math.random(12, 20))
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		local x = size.X * (0.2 + 0.6 * math.random())
		f.Position = UDim2.fromOffset(x, -20)
		f.Rotation = math.random(0, 360)
		f.ZIndex = 25
		f.Parent = root
		local dur = 1.3 + math.random() * 0.9
		TweenService:Create(f, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromOffset(x + (math.random() - 0.5) * 220, size.Y * (0.65 + 0.3 * math.random())),
			Rotation = f.Rotation + math.random(-540, 540),
			BackgroundTransparency = 1,
		}):Play()
		task.delay(dur + 0.05, function()
			f:Destroy()
		end)
	end
end

-- ------------------------------------------------------------------ result card
local function showResult(r: any)
	for _, c in resultCard:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local recipe = Recipes.ById[r.recipeId]
	local function line(text: string, size: number, font: Enum.Font, color: string, order: number)
		local l = Theme.label(text, size, font, Theme.C(color), { TextXAlignment = Enum.TextXAlignment.Center, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order })
		l.Parent = resultCard
		return l
	end
	if r.accepted then
		local stars = string.rep("★", r.stars) .. string.rep("☆", 3 - r.stars)
		-- The drink you just made, beside its stars.
		local row = Instance.new("Frame")
		row.Name = "StarsRow"
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, 64)
		row.LayoutOrder = 1
		local rl = Theme.list(row, true, 10)
		rl.HorizontalAlignment = Enum.HorizontalAlignment.Center
		rl.VerticalAlignment = Enum.VerticalAlignment.Center
		if recipe then
			local thumb = CupPreview.thumbnail(row, recipe, UDim2.fromOffset(60, 64), false)
			thumb.Name = "ServedCup"
			thumb.LayoutOrder = 1
			thumb.BackgroundTransparency = 1
		end
		Theme.label(stars, 44, Theme.Heading, Theme.C("Gold"), { Name = "Stars", LayoutOrder = 2, Size = UDim2.fromOffset(170, 56), TextXAlignment = Enum.TextXAlignment.Center }).Parent = row
		row.Parent = resultCard
		line(if r.stars == 3 then "Perfect cup!" elseif r.stars == 2 then "Great job!" else "Served with a smile!", 26, Theme.Heading, "Ink", 2)
		local coins = "+" .. r.coins .. " 🪙   +" .. r.xp .. " XP"
		if r.tip and r.tip > 0 then
			coins ..= "   (tip +" .. r.tip .. ")"
		end
		if r.bonus and r.bonus > 0 then
			coins ..= "\nFirst drink bonus +" .. r.bonus .. "!"
		end
		line(coins, 20, Theme.Bold, "BrownSugar", 3)
		-- Bonuses earned on top of the base price, one compact line.
		local extras = {}
		if (r.streakCoins or 0) > 0 then
			table.insert(extras, "🔥 Streak x" .. r.streak .. " +" .. r.streakCoins)
		end
		if (r.specialCoins or 0) > 0 then
			table.insert(extras, "⭐ Special +" .. r.specialCoins)
		end
		if (r.masteryCoins or 0) > 0 then
			table.insert(extras, "🏅 Mastery +" .. r.masteryCoins)
		end
		if (r.eventCoins or 0) > 0 then
			table.insert(extras, "⚡ Rush +" .. r.eventCoins)
		end
		if (r.guestCoins or 0) > 0 then
			table.insert(extras, "👑 VIP +" .. r.guestCoins)
		end
		if #extras > 0 then
			line(table.concat(extras, "   "), 16, Theme.Bold, "Matcha", 4).Name = "Bonuses"
		end
		local tips = {}
		for _, n in r.notes do
			if n == "ice" then
				table.insert(tips, "Tip: check the ice level on the order.")
			elseif n == "sweet" then
				table.insert(tips, "Tip: check the sweetness on the order.")
			elseif n == "cup" then
				table.insert(tips, "Tip: check the cup size.")
			elseif n == "unshaken" then
				table.insert(tips, "Tip: shake it for a smoother drink!")
			end
		end
		if r.stars == 2 and #tips == 0 then
			table.insert(tips, "Steep and shake in the zones for 3 stars!")
		end
		if #tips > 0 then
			line(table.concat(tips, "\n"), 15, Theme.Body, "InkSoft", 5)
		end
		AudioController.play(if r.stars == 3 then "perfect" else "happy_customer")
		HUD.flyCoins((r.coins or 0) + (r.bonus or 0))
		if r.stars == 3 or (r.bonus and r.bonus > 0) then
			HUD.confetti()
		end
		task.delay(0.3, function()
			AudioController.play("coins")
		end)
		if (r.tip or 0) > 0 then
			task.delay(0.6, function()
				AudioController.play("tip_coins")
			end)
		end
	else
		line("Almost! 💭", 30, Theme.Heading, "Ink", 1)
		line((r.customer or "The customer") .. " would like a remake of their " .. recipe.name .. ". No coins lost!", 17, Theme.Body, "Ink", 2)
		local missing = {}
		for _, id in r.missing do
			table.insert(missing, Ingredients.ById[id].name)
		end
		local extras = {}
		for _, id in r.extras do
			table.insert(extras, Ingredients.ById[id].name)
		end
		if #missing > 0 then
			line("Missing: " .. table.concat(missing, ", "), 16, Theme.Bold, "BrownSugar", 3)
		end
		if #extras > 0 then
			line("Not in this order: " .. table.concat(extras, ", "), 16, Theme.Bold, "BrownSugar", 4)
		end
		AudioController.play("gentle_oops")
	end
	-- Exactly one button. The very first drink is a big moment: dim the world and wait for
	-- the tap; later results get out of the way on their own.
	local first = r.accepted and r.bonus ~= nil and r.bonus > 0
	local cta = Theme.button(if r.accepted then "Next customer ➜" else "Try again ➜", "Matcha", function()
		HUD.closeResult()
	end, { Name = "NextButton", Size = UDim2.fromOffset(260, 56), LayoutOrder = 20 })
	cta.TextSize = 24
	cta.Parent = resultCard
	resultDim.Visible = first
	resultOpen = true
	resultCard.Visible = true
	applyCoachVisible()
	Theme.pop(resultCard)
	local token = os.clock()
	resultCard:SetAttribute("Token", token)
	if not first then
		task.delay(4.5, function()
			if resultCard:GetAttribute("Token") == token then
				HUD.closeResult()
			end
		end)
	end
end

function HUD.closeResult()
	resultCard.Visible = false
	resultDim.Visible = false
	resultOpen = false
	applyCoachVisible()
end

-- Goal bar on 🛠 Upgrades: progress toward the cheapest upgrade you can buy at your level.
-- The goal bar on the Upgrades button: the cheapest upgrade, except that once the next shop
-- expansion is unlocked it becomes the goal (0.7.1: bot playtests showed players who always buy the
-- cheapest thing never expand). Upgrades can still be bought any time.
function HUD.goalFor(state: any): any?
	local nextTier = Economy.ShopTiers[(state.shopTier or 1) + 1]
	if nextTier and state.level >= nextTier.unlockLevel then
		return { id = "expand", cost = nextTier.cost }
	end
	local goal = nil
	for _, u in Economy.Upgrades do
		if not state.upgrades[u.id] and u.unlockLevel <= state.level and (goal == nil or u.cost < goal.cost) then
			goal = u
		end
	end
	return goal
end

updateGoal = function(state: any)
	if not upgradesButton or not upgradesFill then
		return
	end
	local goal = HUD.goalFor(state)
	local bar = upgradesFill.Parent :: GuiObject
	bar.Visible = goal ~= nil
	local badge = upgradesButton:FindFirstChild("Badge") :: GuiObject?
	if goal then
		upgradesFill.Size = UDim2.fromScale(math.clamp(state.coins / goal.cost, 0, 1), 1)
		upgradesButton:SetAttribute("Goal", goal.id)
	end
	if badge then
		badge.Visible = goal ~= nil and state.coins >= goal.cost
	end
end

HUD._resetWelcome = function() -- headless tests: replay the brand-new-player banner
	welcomeDone = false
end

-- 0.7.1 Cozy rating changed (after placing / storing furniture or repainting).
function HUD.cozyMessage(p: any): (string?, string?)
	if p.up then
		return string.format("%s Your café is now %s! Guests tip +%d 🪙 and wait +%gs longer.", p.icon, p.name, p.tip, p.patience), "Matcha"
	end
	return string.format("%s Cozy rating is now %s.", p.icon, p.name), "Cream"
end

-- Staff news. Seat tips come often, so they toast at most every 25s (coins still count every time).
local lastSeatToast = -math.huge
function HUD.staffMessage(p: any): (string?, string?)
	if p.kind == "helped" then
		local r = Recipes.ById[p.recipeId]
		return string.format("🧋 %s made a %s for a guest! +%d 🪙", p.name or "Your barista", r and r.name or "drink", p.coins or 0), "Taro"
	elseif p.kind == "seatTip" then
		if os.clock() - lastSeatToast < 25 then
			return nil
		end
		lastSeatToast = os.clock()
		return string.format("🍽️ %s got a %d 🪙 tip from a happy guest!", p.name or "Your server", p.coins or 0), "Matcha"
	end
	return nil
end

-- Café event start/end → toast.
function HUD.eventMessage(p: any): (string?, string?)
	if p.kind == "start" and p.view then
		local pct = math.floor((p.view.coinBonus or 0) * 100 + 0.5)
		return string.format("%s %s\n%s for %d:%02d: +%d%% coins on every drink!", p.view.icon or "⚡", p.line or "Rush hour!", p.view.name or "Rush Hour",
			(p.view.left or 0) // 60, (p.view.left or 0) % 60, pct), p.view.color or "Gold"
	elseif p.kind == "end" then
		local s = p.summary or {}
		if (s.served or 0) == 0 then
			return (p.line or "The rush is over.") .. " Catch the next one!", "Cream"
		end
		return string.format("%s You served %d guest%s: +%d bonus 🪙", p.line or "Rush hour is over!", s.served, if s.served == 1 then "" else "s", s.bonus or 0), "Matcha"
	end
	return nil
end

-- Journal familiarity level-up → toast text and colour (nil for nothing to say).
function HUD.journalMessage(p: any): (string?, string?)
	if p.level == 1 then
		return "📔 New guest in your journal: " .. (p.name or "someone new") .. "!", "Cream"
	end
	local bits = {}
	if (p.coins or 0) > 0 then
		table.insert(bits, "+" .. p.coins .. " 🪙")
	end
	if p.furniture then
		local f = Furniture.ById[p.furniture]
		table.insert(bits, "gift: " .. (if f then f.name else "furniture") .. " (in Decorate storage)")
	end
	if p.hint then
		table.insert(bits, "a secret recipe tip (📖 Recipe Book)")
	end
	if p.title then
		table.insert(bits, "title \"" .. p.title .. "\"")
	end
	if p.cup then
		local d = Cups.ById[p.cup]
		table.insert(bits, "cup design: " .. (if d then d.name else "a new cup") .. " (🎨 Decorate › Cups)")
	end
	return string.format("💖 %s is now %s! %s", p.name or "A guest", p.levelName or "a friend", table.concat(bits, ", ")), if p.level >= 4 then "Strawberry" else "Gold"
end

local function onFx(kind: string, p: any)
	if kind == "served" then
		showResult(p)
		-- Milestones queue up as toasts after the result card so they never stack on top of it.
		local later = {}
		if p.accepted and p.streak == Economy.Streak.from then
			table.insert(later, { "🔥 Perfect streak! Bonus coins on every perfect cup until you miss one.", "Strawberry" })
		end
		if p.masteryUp then
			local m = Economy.Mastery[p.masteryUp]
			table.insert(later, { m.icon .. " " .. m.name .. " mastery: " .. Recipes.ById[p.recipeId].name .. "! +" .. (p.masteryReward or 0) .. " 🪙\nThis drink now pays +" .. math.floor(m.bonus * 100 + 0.5) .. "%.", "Gold", "mastery" })
		end
		if p.collection then
			local col = Economy.Collections[p.collection]
			table.insert(later, { "📖 Collection complete! New title: " .. col.title .. "  +" .. (p.collectionReward or 0) .. " 🪙", "Taro", "mastery" })
		end
		if p.newBest and p.seconds then
			table.insert(later, { "⏱ New personal best: " .. Recipes.ById[p.recipeId].name .. " in " .. p.seconds .. "s", "Matcha" })
		end
		for i, t in later do
			task.delay(2 + (i - 1) * 2.6 + (if p.leveledUp then 2.6 else 0), function()
				HUD.toast(t[1], t[2])
				if t[3] then
					AudioController.play(t[3])
				end
			end)
		end
		if p.leveledUp then
			task.delay(1.2, function()
				local unlocked = {}
				for _, ing in Ingredients.List do
					if ing.unlockLevel == p.level then
						table.insert(unlocked, ing.name)
					end
				end
				local msg = "⭐ Shop level " .. p.level .. "!"
				if #unlocked > 0 then
					msg ..= "\nNew ingredients: " .. table.concat(unlocked, ", ")
				end
				for _, r in Recipes.List do
					if r.unlockLevel == p.level and not r.hidden then
						msg ..= "\nNew recipes to learn in the 📖 Recipe Book!"
						break
					end
				end
				HUD.toast(msg, "Gold")
				AudioController.play("upgrade")
			end)
		end
	elseif kind == "discovered" then
		local r = Recipes.ById[p.recipeId]
		HUD.toast("🔍 Secret recipe discovered: " .. r.name .. "! +" .. (p.coins or 0) .. " 🪙\nCustomers may now order it.", "Taro")
		AudioController.play("recipe_discovered")
		HUD.confetti(28)
	elseif kind == "event" then
		local msg, color = HUD.eventMessage(p)
		if msg then
			HUD.toast(msg, color)
		end
		if p.kind == "start" then
			AudioController.play("upgrade")
			AudioController.eventMusic(p.music)
			HUD.confetti(16)
		else
			AudioController.play("coins")
			AudioController.eventMusic(nil)
		end
	elseif kind == "cozy" then
		local msg, color = HUD.cozyMessage(p)
		if msg then
			HUD.toast(msg, color)
			if p.up then
				AudioController.play("mastery")
				HUD.confetti(12)
			end
		end
	elseif kind == "journal" then
		local msg, color = HUD.journalMessage(p)
		if msg then
			-- After the result card / other milestones so toasts don't stack.
			task.delay(if p.level == 1 then 0 else 2.4, function()
				HUD.toast(msg, color)
				AudioController.play(if p.level >= 3 then "mastery" else "tip_coins")
			end)
		end
	elseif kind == "staff" then
		local msg, color = HUD.staffMessage(p)
		if msg then
			HUD.toast(msg, color)
			AudioController.play("tip_coins")
		end
	elseif kind == "lab" then
		local msg, color, sound = HUD.labMessage(p)
		if msg then
			HUD.toast(msg, color)
			AudioController.play(sound)
		end
	end
end

-- Recipe Lab result → toast text, colour, sound (nil text for a secret: "discovered" toasts it).
function HUD.labMessage(p: any): (string?, string, string)
	local r = p.recipeId and Recipes.ById[p.recipeId]
	if p.kind == "secret" then
		return nil, "Taro", "ui_click"
	elseif p.kind == "known" and r then
		return "🧪 That's " .. r.name .. " — you already know it!", "Cream", "happy_customer"
	elseif p.kind == "learnable" and r then
		return "🧪 That's " .. r.name .. "! Learn it in the 📖 Recipe Book to sell it.", "Cream", "happy_customer"
	elseif p.kind == "too_early" then
		if r then
			return "🧪 That's " .. r.name .. " — it unlocks at level " .. p.level .. ".", "Cream", "ui_click"
		end
		return "🧪 Something special is hiding in this cup... come back at level " .. p.level .. "!", "Taro", "book_open"
	elseif p.kind == "close" then
		return string.format("🧪 You're on the trail of a secret! %d of %d right.\n%s\nHint: %s", p.matched, p.total, p.nudge, p.hint), "Taro", "book_open"
	elseif p.kind == "empty" then
		return "🧪 Add a tea or a mix-in first.", "Cream", "gentle_oops"
	end
	return "🧪 Not a recipe yet — keep experimenting! Secret hints are in the 📖 Recipe Book.", "Cream", "ui_click"
end

-- ------------------------------------------------------------------ layout
-- Screen-aware layout. All numbers are design px (screen px / HUD.scale).
-- Reserved areas we never put UI under: Roblox chat (top-left, when shown), the mobile
-- thumbstick (bottom-left) and jump button (bottom-right). The top bar is excluded by
-- ScreenInsets. The player list is disabled (it would cover the top-right stats).
HUD.zones = {} :: { [string]: { x: number, y: number, w: number, h: number } }
-- vp = full viewport (where Roblox draws touch controls); pos = where our ScreenGui starts
-- inside it (safe-area insets). Returned rects are in our design space.
local function computeZones(vp: Vector2, pos: Vector2, s: number, touch: boolean)
	local z = {}
	local phone = math.min(vp.X, vp.Y) < 500
	local function rect(x: number, y: number, w: number, h: number)
		return { x = (x - pos.X) / s, y = (y - pos.Y) / s, w = w / s, h = h / s }
	end
	if touch then
		local jump = if phone then 120 else 170
		local stickW, stickH = if phone then 260 else 330, if phone then 200 else 260
		z.jump = rect(vp.X - jump, vp.Y - jump, jump, jump)
		z.thumbstick = rect(0, vp.Y - stickH, stickW, stickH)
	else
		z.chat = { x = 0, y = 0, w = 430 / s, h = 250 / s } -- chat window sits at the top-left of the safe area
	end
	return z
end

local MENU_W, MENU_H = 5 * 84 + 4 * 10, 70 -- Recipes, Upgrades, Decorate, Journal, Settings

local function layout()
	local vp = workspace.CurrentCamera.ViewportSize
	local area, pos = gui.AbsoluteSize, gui.AbsolutePosition
	if area.X < 1 or area.Y < 1 then
		area, pos = vp, Vector2.zero
	end
	-- Design space is ~1000x380+; never shrink below 0.8 so touch targets stay >= ~44px.
	local s = math.clamp(math.min(area.X / 1000, area.Y / 380), 0.8, 1.25)
	HUD.scale = s
	local uiScale = root:FindFirstChildOfClass("UIScale") :: UIScale
	uiScale.Scale = s
	root.Size = UDim2.fromScale(1 / s, 1 / s)
	local W, H = area.X / s, area.Y / s
	HUD.designSize = Vector2.new(W, H)
	local touch = UserInputService.TouchEnabled
	local zones = computeZones(vp, pos, s, touch)
	HUD.zones = zones

	-- Menu: bottom row centred in the gap between the thumbstick and jump zones (touch),
	-- shrunk with its own UIScale if the gap is narrower than the row.
	local gapL, gapR = 0, W
	if zones.thumbstick then
		gapL = zones.thumbstick.x + zones.thumbstick.w
	end
	if zones.jump then
		gapR = zones.jump.x
	end
	local menuScale = math.clamp((gapR - gapL - 16) / MENU_W, 0.75, 1)
	local menuUiScale = menuButtons:FindFirstChildOfClass("UIScale") :: UIScale
	menuUiScale.Scale = menuScale
	menuButtons.AnchorPoint = Vector2.new(0.5, 1)
	menuButtons.Position = UDim2.new(0, (gapL + gapR) / 2, 1, -10)
	menuButtons.Size = UDim2.fromOffset(MENU_W, MENU_H)
	local menuTop = H - 10 - MENU_H * menuScale
	local menuLeft = (gapL + gapR) / 2 - MENU_W * menuScale / 2

	-- Order card: right side, must end above the jump button (touch) and the menu row if they overlap.
	local bottomLimit = H - 12
	if zones.jump then
		bottomLimit = math.min(bottomLimit, zones.jump.y - 8)
	end
	if menuLeft + MENU_W * menuScale > W - 12 - ORDER_W then
		bottomLimit = math.min(bottomLimit, menuTop - 8)
	end
	local cardMax = bottomLimit - 70
	-- Fixed parts: padding 24, title 32 (+ "Order for" 22 unless compact), list gaps of 2.
	compactOrder = cardMax < 24 + 22 + 32 + 6 * 24
	local header = 24 + 32 + (if compactOrder then 0 else 24)
	maxOrderRows = math.max(2, math.floor((cardMax - header) / 24))
	orderBudget = cardMax - header

	-- Coach: top-left when there is room beside the stat pills (phones: keeps it above the
	-- thumbstick), otherwise below the pills between chat (if any) and the order card.
	local statsW = 86 + 128 + 130 + 2 * 8
	local left = 12
	if zones.chat then
		left = math.max(left, zones.chat.x + zones.chat.w + 12)
	end
	local topRight = W - 12 - statsW - 12
	local coachX, coachY, width
	if topRight - left >= 320 then
		width = math.min(topRight - left, 470)
		coachX, coachY = left, 10
	else
		local right = W - 12 - ORDER_W - 12
		width = math.clamp(right - left, 260, 470)
		coachX, coachY = left + math.max(0, (right - left - width) / 2), 64
	end
	-- Decor bar (520x116 at full size): beside the pills if it fits; otherwise below them on
	-- desktop, or shrunk beside them on touch screens (below would hit the thumbstick).
	local room = topRight - left
	if room >= 440 or zones.thumbstick then
		HUD.decorSlot = { x = left, y = 10, scale = math.min(1, room / 520) }
	else
		HUD.decorSlot = { x = left, y = 64, scale = math.min(1, (W - 12 - left) / 520) }
	end
	if HUD.onLayout then
		HUD.onLayout()
	end
	coach.AnchorPoint = Vector2.new(0, 0)
	coach.Position = UDim2.fromOffset(coachX, coachY)
	coach.Size = UDim2.fromOffset(width, 0)
	toastHolder.Position = UDim2.new(0, coachX + width / 2, 0, coachY + 126)

	-- Welcome banner: top centre, nudged right of the thumbstick (short phones) or chat (desktop).
	local wcx = W / 2
	if zones.thumbstick and 10 + 124 > zones.thumbstick.y then
		wcx = math.max(wcx, zones.thumbstick.x + zones.thumbstick.w + 8 + 200)
	end
	if zones.chat and wcx - 200 < zones.chat.x + zones.chat.w then
		wcx = zones.chat.x + zones.chat.w + 8 + 200
	end
	welcome.Position = UDim2.fromOffset(wcx, 10)

	-- Station panel: full size at the bottom centre, unless it would sit under the desktop
	-- chat window; then shrink it to fit below (or beside) the chat.
	local sp = root:FindFirstChild("StationPanel") :: GuiObject?
	local panelH = 340
	if sp then
		local spScale = sp:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
		spScale.Parent = sp
		-- The Brewer uses a smaller bottom sheet; read the real size.
		local pw, ph = sp.Size.X.Offset, sp.Size.Y.Offset
		local k, cx = 1, W / 2
		if zones.chat then
			local chatBottom, chatRight = zones.chat.y + zones.chat.h, zones.chat.x + zones.chat.w
			local fullLeft, fullTop = W / 2 - pw / 2, H - 10 - ph
			if fullLeft < chatRight and fullTop < chatBottom then
				local below = math.min(1, (H - 10 - chatBottom - 8) / ph, (W - 24) / pw)
				local beside = math.min(1, (W - chatRight - 24) / pw, (H - 20) / ph)
				if beside > below then
					k, cx = beside, (chatRight + W) / 2
				else
					k = below
				end
			end
		end
		spScale.Scale = k
		sp.Position = UDim2.new(0, cx, 1, -10)
		panelH = ph * k
	end
	-- Short screens: the stat pills would sit under an open station panel.
	statsFrame.Visible = not (stationOpen and H - 10 - panelH < 64)

	-- While a station panel is open the coach would sit under it on short screens.
	coachSuppressed = stationOpen and (H - 10 - panelH) < 64 + 130
	applyCoachVisible()
	if lastState then
		renderOrder(lastState)
	end
end
HUD._layout = layout

function HUD.setStationOpen(open: boolean)
	stationOpen = open
	if open and welcome.Visible then
		welcome.Visible = false -- the player is already playing; get out of the way
	end
	-- On narrow screens the station panel and the order card would overlap; the panel
	-- shows the order itself, so hide the card while it is open. The menu row sits under
	-- the panel, so it hides too.
	local designWidth = if HUD.designSize then HUD.designSize.X else 1000
	hideOrderCard = open and designWidth < 1150
	orderCard.Visible = not hideOrderCard and not hideWaiting and not decorOpen
	menuButtons.Visible = not open and not decorOpen
	-- Touch: hide Roblox's thumbstick/jump while working a station so taps can't hit them.
	-- (The ✕ button closes the panel; walking away is not needed.)
	if UserInputService.TouchEnabled then
		pcall(function()
			GuiService.TouchControlsEnabled = not open
		end)
	end
	layout()
end

-- Decorating hides the coach, order card and menu row; touch controls stay so you can walk.
function HUD.setDecorOpen(open: boolean)
	decorOpen = open
	if open and welcome.Visible then
		welcome.Visible = false
	end
	HUD.setStationOpen(false)
	if lastState then
		renderOrder(lastState)
	end
end

function HUD.init(): Frame
	local player = Players.LocalPlayer
	gui = Instance.new("ScreenGui")
	gui.Name = "BobaUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	Instance.new("UIScale").Parent = root
	root.Parent = gui
	HUD.root = root

	-- Top-right stats
	local stats = Instance.new("Frame")
	statsFrame = stats
	stats.Name = "Stats"
	stats.BackgroundTransparency = 1
	stats.AnchorPoint = Vector2.new(1, 0)
	stats.Position = UDim2.new(1, -12, 0, 10)
	stats.Size = UDim2.fromOffset(420, 64)
	local l = Theme.list(stats, true, 8, Enum.HorizontalAlignment.Right)
	l.VerticalAlignment = Enum.VerticalAlignment.Top
	repLabel = pill(stats, "💗 0", "Strawberry", 86, 1)
	local lvlWrap = Theme.panel({ Size = UDim2.fromOffset(128, 46), BackgroundColor3 = Theme.C("Taro"), LayoutOrder = 2 })
	levelLabel = Theme.label("⭐ Lv 1", 20, Theme.Heading, Theme.C("Ink"), { Size = UDim2.new(1, 0, 0, 30), TextXAlignment = Enum.TextXAlignment.Center })
	levelLabel.Parent = lvlWrap
	local barBg = Instance.new("Frame")
	barBg.BackgroundColor3 = Theme.C("CreamLight")
	barBg.Position = UDim2.new(0, 10, 1, -14)
	barBg.Size = UDim2.new(1, -20, 0, 8)
	Theme.corner(barBg, 4)
	barBg.Parent = lvlWrap
	levelFill = Instance.new("Frame")
	levelFill.BackgroundColor3 = Theme.C("BrownSugar")
	levelFill.Size = UDim2.fromScale(0, 1)
	Theme.corner(levelFill, 4)
	levelFill.Parent = barBg
	lvlWrap.Parent = stats
	coinLabel = pill(stats, "🪙 0", "Gold", 130, 3)
	stats.Parent = root

	-- Order card (right side)
	orderCard = Theme.panel({ Name = "OrderCard", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 70), Size = UDim2.fromOffset(270, 0), AutomaticSize = Enum.AutomaticSize.Y })
	Theme.pad(orderCard, 12)
	orderBody = orderCard
	Theme.list(orderCard, false, 2)
	orderCard.Parent = root

	-- Menu buttons: bottom-center row (positioned by layout()).
	menuButtons = Instance.new("Frame")
	menuButtons.Name = "MenuButtons"
	Instance.new("UIScale").Parent = menuButtons
	menuButtons.BackgroundTransparency = 1
	Theme.list(menuButtons, true, 10, Enum.HorizontalAlignment.Center)
	menuButtons.Parent = root

	-- Coach chip: mascot + one short line + "Step N of M" (positioned by layout()).
	coach = Theme.panel({ Name = "Coach", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(470, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme.C("CreamLight"), Visible = false, ZIndex = 6 })
	Theme.corner(coach, 28)
	local coachStroke = coach:FindFirstChildOfClass("UIStroke") :: UIStroke
	coachStroke.Color = Theme.C("Strawberry")
	coachStroke.Transparency = 0
	Theme.pad(coach, 6)
	Theme.list(coach, false, 6, Enum.HorizontalAlignment.Center)
	local coachRow = Instance.new("Frame")
	coachRow.Name = "Row"
	coachRow.BackgroundTransparency = 1
	coachRow.Size = UDim2.new(1, 0, 0, 48)
	coachRow.LayoutOrder = 1
	coachRow.Parent = coach
	local mascot = Theme.label("🐱", 26, Theme.Heading, Theme.C("Ink"), { Name = "Mascot", Size = UDim2.fromOffset(48, 48), TextXAlignment = Enum.TextXAlignment.Center })
	mascot.BackgroundTransparency = 0
	mascot.BackgroundColor3 = Theme.C("Strawberry")
	Theme.corner(mascot, 24)
	mascot.Parent = coachRow
	coachMascot, coachStrokeRef = mascot, coachStroke
	coachText = Theme.label("", 20, Theme.Heading, Theme.C("Ink"), { Name = "Line", Position = UDim2.fromOffset(58, 2), Size = UDim2.new(1, -64, 0, 26), TextScaled = true })
	local maxSize = Instance.new("UITextSizeConstraint")
	maxSize.MaxTextSize = 20
	maxSize.Parent = coachText
	coachText.Parent = coachRow
	coachSub = Theme.label("", 13, Theme.Body, Theme.C("InkSoft"), { Name = "Sub", Position = UDim2.fromOffset(58, 28), Size = UDim2.new(1, -64, 0, 18) })
	coachSub.Parent = coachRow
	coachButtons = Instance.new("Frame")
	coachButtons.Name = "Buttons"
	coachButtons.BackgroundTransparency = 1
	coachButtons.Size = UDim2.new(1, 0, 0, 44)
	coachButtons.LayoutOrder = 2
	coachButtons.Visible = false
	Theme.list(coachButtons, true, 10, Enum.HorizontalAlignment.Center)
	coachButtons.Parent = coach
	coach.Parent = root

	-- Welcome banner (first 3 seconds of a brand-new player).
	welcome = Theme.panel({ Name = "Welcome", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(400, 124), Visible = false, ZIndex = 12 })
	Theme.corner(welcome, 26)
	local welcomeStroke = welcome:FindFirstChildOfClass("UIStroke") :: UIStroke
	welcomeStroke.Color = Theme.C("Strawberry")
	welcomeStroke.Thickness = 4
	welcomeStroke.Transparency = 0
	Theme.label("WELCOME TO", 16, Theme.Heading, Theme.C("InkSoft"), { Position = UDim2.fromOffset(0, 10), Size = UDim2.new(1, 0, 0, 20), TextXAlignment = Enum.TextXAlignment.Center }).Parent = welcome
	local wTitle = Theme.label("Your Boba ☕", 40, Theme.Heading, Theme.C("Ink"), { Name = "Title", Position = UDim2.fromOffset(16, 32), Size = UDim2.new(1, -32, 0, 48), TextScaled = true, TextXAlignment = Enum.TextXAlignment.Center })
	local wMax = Instance.new("UITextSizeConstraint")
	wMax.MaxTextSize = 40
	wMax.Parent = wTitle
	wTitle.Parent = welcome
	Theme.label("Your very own boba stand!", 18, Theme.Bold, Theme.C("BrownSugar"), { Position = UDim2.fromOffset(0, 86), Size = UDim2.new(1, 0, 0, 24), TextXAlignment = Enum.TextXAlignment.Center }).Parent = welcome
	welcome.Parent = root

	toastHolder = Instance.new("Frame")
	toastHolder.BackgroundTransparency = 1
	toastHolder.AnchorPoint = Vector2.new(0.5, 0)
	toastHolder.Position = UDim2.new(0.5, 0, 0, 120)
	toastHolder.Size = UDim2.fromOffset(420, 300)
	Theme.list(toastHolder, false, 8, Enum.HorizontalAlignment.Center).VerticalAlignment = Enum.VerticalAlignment.Top
	toastHolder.ZIndex = 20
	toastHolder.Parent = root

	-- Dims the world behind the first serve result so the reward is the only thing on screen.
	resultDim = Instance.new("Frame")
	resultDim.Name = "ResultDim"
	resultDim.BackgroundColor3 = Theme.C("Ink")
	resultDim.BackgroundTransparency = 0.55
	resultDim.BorderSizePixel = 0
	resultDim.Size = UDim2.fromScale(1, 1)
	resultDim.Active = true
	resultDim.Visible = false
	resultDim.ZIndex = 14
	resultDim.Parent = root

	resultCard = Theme.panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromOffset(380, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false, ZIndex = 15 })
	Theme.pad(resultCard, 14)
	Theme.list(resultCard, false, 4, Enum.HorizontalAlignment.Center)
	resultCard.Active = true
	resultCard.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			HUD.closeResult()
		end
	end)
	resultCard.Parent = root

	gui.Parent = player:WaitForChild("PlayerGui")
	layout()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)

	Store.onChange(function(state)
		lastState = state
		eventAt = os.clock()
		local eq = state.cups and state.cups.equipped
		CupPreview.design = eq and Cups.ById[eq] or nil
		if lastCoins and state.coins > lastCoins then
			Theme.pop(coinLabel.Parent :: GuiObject)
		end
		lastCoins = state.coins
		coinLabel.Text = "🪙 " .. state.coins
		levelLabel.Text = "⭐ Lv " .. state.level
		levelFill.Size = UDim2.fromScale(if state.levelNeed > 0 then state.levelInto / state.levelNeed else 1, 1)
		repLabel.Text = "💗 " .. state.reputation
		-- Progressive reveal: a brand-new player sees only coins + ⚙ until the first serve.
		local fresh = not state.tutorial.done and ((state.stats and state.stats.served) or 0) == 0
		;(repLabel.Parent :: GuiObject).Visible = not fresh
		;(levelLabel.Parent :: GuiObject).Visible = not fresh
		local revealed = false
		for _, b in menuButtons:GetChildren() do
			if b:IsA("GuiButton") and b.Name ~= "Settings" then
				if b.Visible == fresh and not fresh then
					revealed = true
				end
				b.Visible = not fresh
				if revealed and not fresh then
					Theme.pop(b)
				end
			end
		end
		hideWaiting = fresh and state.order == nil
		orderCard.Visible = not hideOrderCard and not hideWaiting and not decorOpen
		updateGoal(state)
		maybeWelcome(state)
		renderOrder(state)
		renderCoach(state)
		Theme.reducedMotion = state.settings.reducedMotion == true
		AudioController.setVolumes(state.settings.music, state.settings.sfx, state.settings.ambience)
	end)
	Store.onFx(onFx)
	-- Event countdown ticks once a second (only while an event runs).
	task.spawn(function()
		while root.Parent do
			task.wait(1)
			if lastState and lastState.event and lastState.tutorial.done then
				renderCoach(lastState)
			end
		end
	end)
	return root
end

function HUD.addMenuButton(icon: string, text: string, color: string, onClick: () -> ())
	local b = Theme.button(icon .. "\n" .. text, color, onClick, { Name = text, Size = UDim2.fromOffset(84, 70) })
	b.TextSize = 15
	if text == "Upgrades" then
		-- Goal bar + "NEW!" badge: the first thing to save up for (see updateGoal).
		local bar = Instance.new("Frame")
		bar.Name = "GoalBar"
		bar.BackgroundColor3 = Theme.C("CreamLight")
		bar.BorderSizePixel = 0
		bar.Position = UDim2.new(0, 10, 1, -11)
		bar.Size = UDim2.new(1, -20, 0, 6)
		Theme.corner(bar, 3)
		bar.Parent = b
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.BackgroundColor3 = Theme.C("Gold")
		fill.BorderSizePixel = 0
		fill.Size = UDim2.fromScale(0, 1)
		Theme.corner(fill, 3)
		fill.Parent = bar
		Theme.badge(b, "NEW!", "Warn", 46)
		;(b:FindFirstChild("Badge") :: GuiObject).Visible = false
		upgradesButton, upgradesFill = b, fill
	end
	b.Parent = menuButtons
	if Store.state then
		local st = Store.state
		b.Visible = b.Name == "Settings" or st.tutorial.done or ((st.stats and st.stats.served) or 0) > 0
		updateGoal(st)
	end
end

function HUD.stationName(station: string): string
	return STATION_NAMES[station] or station
end

return HUD
