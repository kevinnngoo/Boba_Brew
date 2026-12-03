--!strict
-- Main HUD: responsive root, coins/level/reputation, live order checklist, menu buttons,
-- toasts, the serve-result card, and the tutorial coach (teaches through play, skippable).
-- Layout avoids the Roblox top bar (CoreUISafeInsets), chat (top-left) and the mobile
-- thumbstick (bottom-left) / jump button (bottom-right).
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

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
	Theme.label("Order for " .. (order.customer or "a customer"), 14, Theme.Bold, Theme.C("InkSoft")).Parent = orderBody
	Theme.label(recipe.name, 24, Theme.Heading, Theme.C("Ink")).Parent = orderBody
	for i, c in Guide.checklist(recipe, order, state.drink) do
		local l = Theme.label((if c.done then "✓  " else "○  ") .. itemName(c.kind, c.id), 16, if c.done then Theme.Bold else Theme.Body,
			if c.done then Theme.C("Good") else Theme.C("Ink"), { Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 10 + i })
		l.Parent = orderBody
	end
	for _, id in Guide.extras(recipe, state.drink) do
		local l = Theme.label("✕  " .. Ingredients.ById[id].name .. " (not in this order)", 14, Theme.Bold, Theme.C("Warn"), { LayoutOrder = 99 })
		l.Parent = orderBody
	end
end

-- ------------------------------------------------------------------ coach / tutorial
local function setCoach(text: string?, buttons: { { any } }?)
	coach.Visible = text ~= nil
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
local function rescale()
	local cam = workspace.CurrentCamera
	local size = cam.ViewportSize
	-- Design space is ~1000x560; never shrink below 0.8 so touch targets stay >= ~44px.
	local s = math.clamp(math.min(size.X / 1000, size.Y / 440), 0.8, 1.25)
	HUD.scale = s
	local uiScale = root:FindFirstChildOfClass("UIScale") :: UIScale
	uiScale.Scale = s
	root.Size = UDim2.fromScale(1 / s, 1 / s)
end

function HUD.setStationOpen(open: boolean)
	-- On narrow screens the station panel and the order card would overlap; the panel
	-- shows the order itself, so hide the card while it is open.
	local designWidth = workspace.CurrentCamera.ViewportSize.X / HUD.scale
	hideOrderCard = open and designWidth < 1150
	orderCard.Visible = not hideOrderCard
	menuButtons.Visible = not open or designWidth >= 1150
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
	orderCard = Theme.panel({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 70), Size = UDim2.fromOffset(270, 0), AutomaticSize = Enum.AutomaticSize.Y })
	Theme.pad(orderCard, 12)
	orderBody = orderCard
	Theme.list(orderCard, false, 2)
	orderCard.Parent = root

	-- Left menu buttons (between chat and thumbstick)
	menuButtons = Instance.new("Frame")
	menuButtons.BackgroundTransparency = 1
	menuButtons.AnchorPoint = Vector2.new(0, 0.5)
	menuButtons.Position = UDim2.new(0, 12, 0.42, 0)
	menuButtons.Size = UDim2.fromOffset(84, 250)
	Theme.list(menuButtons, false, 10)
	menuButtons.Parent = root

	-- Coach (top center)
	coach = Theme.panel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(470, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme.C("Cream"), Visible = false, ZIndex = 6 })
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
	rescale()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

	Store.onChange(function(state)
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
