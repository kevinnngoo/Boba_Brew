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
local Guide = require(Shared.Logic.Guide)

local Theme = require(script.Parent.Theme)
local Store = require(script.Parent.Store)
local AudioController = require(script.Parent.AudioController)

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
local menuButtons: Frame
local lastCoins: number? = nil
local hideOrderCard = false
local stationOpen = false
local coachWanted = false
local maxOrderRows = 20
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
	if not compactOrder then
		Theme.label("Order for " .. (order.customer or "a customer"), 14, Theme.Bold, Theme.C("InkSoft")).Parent = orderBody
	end
	Theme.label(recipe.name, 24, Theme.Heading, Theme.C("Ink"), { TextTruncate = Enum.TextTruncate.AtEnd }).Parent = orderBody
	local checks = Guide.checklist(recipe, order, state.drink)
	local extras = Guide.extras(recipe, state.drink)
	-- Short screens: every row costs one line of a fixed budget (maxOrderRows). Wrong extras
	-- always show (they are the most useful feedback); finished steps collapse into one line
	-- and leftover steps into "…and N more", so the card never reaches the jump button.
	local extraLines = math.min(#extras, math.max(1, maxOrderRows - 3))
	local avail = math.max(3, maxOrderRows - extraLines)
	local rows = checks
	if #checks > avail then
		rows = {}
		local done = 0
		local undone = {}
		for _, c in checks do
			if c.done then
				done += 1
			else
				table.insert(undone, c)
			end
		end
		local slots = avail - (if done > 0 then 1 else 0)
		if #undone > slots then
			slots -= 1 -- room for the "…and N more" line
		end
		slots = math.max(1, slots)
		for i = 1, math.min(slots, #undone) do
			table.insert(rows, undone[i])
		end
		local hidden = #undone - #rows
		if done > 0 then
			Theme.label("✓  " .. done .. " step" .. (if done == 1 then "" else "s") .. " done", 16, Theme.Bold, Theme.C("Good"), { Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 5 }).Parent = orderBody
		end
		if hidden > 0 then
			Theme.label("…and " .. hidden .. " more", 14, Theme.Body, Theme.C("InkSoft"), { Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 98 }).Parent = orderBody
		end
	end
	for i, c in rows do
		local l = Theme.label((if c.done then "✓  " else "○  ") .. itemName(c.kind, c.id), 16, if c.done then Theme.Bold else Theme.Body,
			if c.done then Theme.C("Good") else Theme.C("Ink"), { Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 10 + i })
		l.Parent = orderBody
	end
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
local function setCoach(text: string?, buttons: { { any } }?)
	coachWanted = text ~= nil
	coach.Visible = coachWanted and not coachSuppressed
	coachText.Text = text or ""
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
end

local function renderCoach(state: any)
	local tut = state.tutorial
	if tut.done then
		setCoach(nil)
		return
	end
	local skip = { "Skip tutorial", "Cream", function()
		Store.tutorial("skip")
	end }
	if tut.step >= 2 then
		setCoach("Amazing first drink! 🎉 Open the 📖 Recipe Book to learn new drinks, and 🛠 Upgrades to make your shop even cozier.", {
			{ "Got it!", "Matcha", function()
				Store.tutorial("finish")
			end },
		})
		return
	end
	local order = state.order
	if not order then
		setCoach("Welcome to Boba Brew! ☕ This little stand is all yours. Your first customer is on the way...", { skip })
		return
	end
	local recipe = Recipes.ById[order.recipeId]
	local d = state.drink
	local nextSt = Guide.nextStation(recipe, order, d)
	local msg
	if nextSt == "Brewer" and not d.cup then
		msg = "A customer! Walk to the glowing ▼ Tea Brewer and press E (or tap the button) to grab a cup."
	elseif nextSt == "Brewer" then
		msg = "Pick " .. Ingredients.ById[recipe.tea].name .. ", then HOLD the steep button and let go in the green zone."
	elseif nextSt == "Mixins" then
		msg = "Now add milk at the ▼ Mix-in Fridge. The Order badge shows what they want!"
	elseif nextSt == "Toppings" then
		msg = "Scoop some Tapioca Pearls at the ▼ Topping Bar."
	elseif nextSt == "IceSugar" then
		msg = "Pick the ice and sweetness the customer asked for at the ▼ Ice & Sugar station."
	elseif nextSt == "ShakeSeal" then
		msg = if d.shaken then "Now press Seal it! 🔒" else "Shake it! Tap when the heart is in the pink zone, then seal the cup."
	elseif nextSt == "Counter" then
		msg = "Bring it to the ▼ Counter and serve your customer! 🛎️"
	end
	setCoach(msg, { skip })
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
		line(stars, 44, Theme.Heading, "Gold", 1)
		line(if r.stars == 3 then "Perfect cup!" elseif r.stars == 2 then "Great job!" else "Served with a smile!", 26, Theme.Heading, "Ink", 2)
		local coins = "+" .. r.coins .. " 🪙   +" .. r.xp .. " XP"
		if r.tip and r.tip > 0 then
			coins ..= "   (tip +" .. r.tip .. ")"
		end
		if r.bonus and r.bonus > 0 then
			coins ..= "\nFirst drink bonus +" .. r.bonus .. "!"
		end
		line(coins, 20, Theme.Bold, "BrownSugar", 3)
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
			line(table.concat(tips, "\n"), 15, Theme.Body, "InkSoft", 4)
		end
		AudioController.play(if r.stars == 3 then "perfect" else "happy_customer")
		task.delay(0.3, function()
			AudioController.play("coins")
		end)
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
	resultCard.Visible = true
	Theme.pop(resultCard)
	local token = os.clock()
	resultCard:SetAttribute("Token", token)
	task.delay(4.5, function()
		if resultCard:GetAttribute("Token") == token then
			resultCard.Visible = false
		end
	end)
end

local function onFx(kind: string, p: any)
	if kind == "served" then
		showResult(p)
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
	end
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

local MENU_W, MENU_H = 4 * 84 + 3 * 10, 70
local ORDER_W = 270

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
	coach.AnchorPoint = Vector2.new(0, 0)
	coach.Position = UDim2.fromOffset(coachX, coachY)
	coach.Size = UDim2.fromOffset(width, 0)
	toastHolder.Position = UDim2.new(0, coachX + width / 2, 0, coachY + 126)

	-- Station panel: full size at the bottom centre, unless it would sit under the desktop
	-- chat window; then shrink it to fit below (or beside) the chat.
	local sp = root:FindFirstChild("StationPanel") :: GuiObject?
	if sp then
		local spScale = sp:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
		spScale.Parent = sp
		local pw, ph = 700, 340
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
	end
	-- Short screens: the stat pills would sit under an open station panel.
	statsFrame.Visible = not (stationOpen and H - 10 - 340 < 64)

	-- While a station panel is open the coach would sit under it on short screens.
	coachSuppressed = stationOpen and (H - 350) < 64 + 130
	coach.Visible = coachWanted and not coachSuppressed
	if lastState then
		renderOrder(lastState)
	end
end
HUD._layout = layout

function HUD.setStationOpen(open: boolean)
	stationOpen = open
	-- On narrow screens the station panel and the order card would overlap; the panel
	-- shows the order itself, so hide the card while it is open. The menu row sits under
	-- the panel, so it hides too.
	local designWidth = if HUD.designSize then HUD.designSize.X else 1000
	hideOrderCard = open and designWidth < 1150
	orderCard.Visible = not hideOrderCard
	menuButtons.Visible = not open
	-- Touch: hide Roblox's thumbstick/jump while working a station so taps can't hit them.
	-- (The ✕ button closes the panel; walking away is not needed.)
	if UserInputService.TouchEnabled then
		pcall(function()
			GuiService.TouchControlsEnabled = not open
		end)
	end
	layout()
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

	-- Coach (top center)
	coach = Theme.panel({ Name = "Coach", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(470, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme.C("Cream"), Visible = false, ZIndex = 6 })
	Theme.pad(coach, 10)
	Theme.list(coach, false, 6, Enum.HorizontalAlignment.Center)
	coachText = Theme.label("", 17, Theme.Bold, Theme.C("Ink"), { AutomaticSize = Enum.AutomaticSize.Y, TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 1 })
	coachText.Parent = coach
	coachButtons = Instance.new("Frame")
	coachButtons.BackgroundTransparency = 1
	coachButtons.Size = UDim2.new(1, 0, 0, 44)
	coachButtons.LayoutOrder = 2
	Theme.list(coachButtons, true, 10, Enum.HorizontalAlignment.Center)
	coachButtons.Parent = coach
	coach.Parent = root

	toastHolder = Instance.new("Frame")
	toastHolder.BackgroundTransparency = 1
	toastHolder.AnchorPoint = Vector2.new(0.5, 0)
	toastHolder.Position = UDim2.new(0.5, 0, 0, 120)
	toastHolder.Size = UDim2.fromOffset(420, 300)
	Theme.list(toastHolder, false, 8, Enum.HorizontalAlignment.Center).VerticalAlignment = Enum.VerticalAlignment.Top
	toastHolder.ZIndex = 20
	toastHolder.Parent = root

	resultCard = Theme.panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromOffset(380, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false, ZIndex = 15 })
	Theme.pad(resultCard, 14)
	Theme.list(resultCard, false, 4, Enum.HorizontalAlignment.Center)
	resultCard.Active = true
	resultCard.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			resultCard.Visible = false
		end
	end)
	resultCard.Parent = root

	gui.Parent = player:WaitForChild("PlayerGui")
	layout()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)

	Store.onChange(function(state)
		lastState = state
		if lastCoins and state.coins > lastCoins then
			Theme.pop(coinLabel.Parent :: GuiObject)
		end
		lastCoins = state.coins
		coinLabel.Text = "🪙 " .. state.coins
		levelLabel.Text = "⭐ Lv " .. state.level
		levelFill.Size = UDim2.fromScale(if state.levelNeed > 0 then state.levelInto / state.levelNeed else 1, 1)
		repLabel.Text = "💗 " .. state.reputation
		renderOrder(state)
		renderCoach(state)
		Theme.reducedMotion = state.settings.reducedMotion == true
		AudioController.setVolumes(state.settings.music, state.settings.sfx)
	end)
	Store.onFx(onFx)
	return root
end

function HUD.addMenuButton(icon: string, text: string, color: string, onClick: () -> ())
	local b = Theme.button(icon .. "\n" .. text, color, onClick, { Size = UDim2.fromOffset(84, 70) })
	b.TextSize = 15
	b.Parent = menuButtons
end

function HUD.stationName(station: string): string
	return STATION_NAMES[station] or station
end

return HUD
