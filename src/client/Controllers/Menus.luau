--!strict
-- Modal menus: Recipe Book (collection), Upgrades, Settings. One open at a time.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ingredients = require(Shared.Config.Ingredients)
local Recipes = require(Shared.Config.Recipes)
local Economy = require(Shared.Config.Economy)

local Theme = require(script.Parent.Theme)
local Store = require(script.Parent.Store)
local AudioController = require(script.Parent.AudioController)
local CupPreview = require(script.Parent.CupPreview)

local Menus = {}
local root: Frame
local modal: Frame
local titleLabel: TextLabel
local body: ScrollingFrame
local currentMenu: string? = nil
local toastFn: (string, string?) -> () = function() end

local SHOP_ERRORS = { coins = "Not enough coins yet. Serve a few more drinks!", level = "Reach a higher shop level first!", owned = "You already have this!" }

local function clear()
	for _, c in body:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function ingredientLine(r: any): string
	local parts = {}
	if r.tea then
		table.insert(parts, Ingredients.ById[r.tea].name)
	end
	for _, id in r.addins do
		table.insert(parts, Ingredients.ById[id].name)
	end
	for _, id in r.toppings do
		table.insert(parts, Ingredients.ById[id].name)
	end
	return table.concat(parts, " + ")
end

local function buy(kind: string, id: string)
	local ok, err = Store.shop(kind, id)
	if ok then
		AudioController.play("upgrade")
		toastFn(if kind == "recipe" then "📖 New recipe learned! Customers can order it now." else "🛠 Upgrade bought!", "Matcha")
	else
		AudioController.play("gentle_oops")
		toastFn(SHOP_ERRORS[err or ""] or "Couldn't buy that right now.", "Strawberry")
	end
end

local function card(height: number, order: number): Frame
	local f = Theme.panel({ Size = UDim2.new(1, -16, 0, height), BackgroundColor3 = Theme.C("Cream"), LayoutOrder = order })
	f.Parent = body
	return f
end

local function renderRecipes(state: any)
	local known, total = 0, 0
	for i, r in Recipes.List do
		local e = state.recipes[r.id] or {}
		local isKnown = e.learned or e.discovered
		total += 1
		if isKnown then
			known += 1
		end
		local secretHidden = r.hidden and not e.discovered
		local c = card(124, i)
		CupPreview.thumbnail(c, r, UDim2.fromOffset(100, 108), secretHidden or not isKnown).Position = UDim2.fromOffset(8, 8)
		local info = Instance.new("Frame")
		info.BackgroundTransparency = 1
		info.Position = UDim2.fromOffset(120, 8)
		info.Size = UDim2.new(1, -300, 1, -16)
		Theme.list(info, false, 2).VerticalAlignment = Enum.VerticalAlignment.Top
		info.Parent = c
		Theme.label(if secretHidden then "??? Secret Recipe" else r.name, 22, Theme.Heading, Theme.C("Ink")).Parent = info
		if secretHidden then
			Theme.label("Hint: " .. r.hint, 15, Theme.Body, Theme.C("BrownSugar"), { Size = UDim2.new(1, 0, 0, 40) }).Parent = info
			Theme.label("Experiment at your stations" .. (if r.unlockLevel > state.level then " (from Lv " .. r.unlockLevel .. ")" else "") .. ". Seal the right combo to discover it!", 13, Theme.Body, Theme.C("InkSoft"), { Size = UDim2.new(1, 0, 0, 34) }).Parent = info
		else
			Theme.label(ingredientLine(r), 15, Theme.Bold, Theme.C("BrownSugar")).Parent = info
			Theme.label(r.description, 14, Theme.Body, Theme.C("InkSoft"), { Size = UDim2.new(1, 0, 0, 36) }).Parent = info
		end
		local side = Instance.new("Frame")
		side.BackgroundTransparency = 1
		side.AnchorPoint = Vector2.new(1, 0.5)
		side.Position = UDim2.new(1, -10, 0.5, 0)
		side.Size = UDim2.fromOffset(170, 100)
		Theme.list(side, false, 4, Enum.HorizontalAlignment.Center)
		side.Parent = c
		if isKnown then
			local stars = string.rep("★", e.best or 0) .. string.rep("☆", 3 - (e.best or 0))
			Theme.label(stars, 24, Theme.Heading, Theme.C("Gold"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
			Theme.label("Made " .. (e.made or 0) .. "×", 15, Theme.Bold, Theme.C("InkSoft"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
		elseif r.hidden then
			Theme.label("🔍 Secret", 18, Theme.Heading, Theme.C("Taro"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
		elseif r.unlockLevel > state.level then
			Theme.label("🔒 Reach Lv " .. r.unlockLevel, 17, Theme.Heading, Theme.C("InkSoft"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
			Theme.label("then " .. r.unlockCost .. " 🪙", 15, Theme.Bold, Theme.C("InkSoft"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
		else
			local can = state.coins >= r.unlockCost
			local b = Theme.button("Learn · " .. r.unlockCost .. " 🪙", if can then "Matcha" else "Stone", function()
				buy("recipe", r.id)
			end, { Size = UDim2.fromOffset(160, 50) })
			b.TextSize = 17
			b.Parent = side
			if not can then
				Theme.label("Need " .. (r.unlockCost - state.coins) .. " more", 13, Theme.Body, Theme.C("InkSoft"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
			end
		end
	end
	titleLabel.Text = string.format("📖 Recipe Book  (%d/%d)", known, total)
end

local function renderUpgrades(state: any)
	titleLabel.Text = "🛠 Shop Upgrades"
	for i, u in Economy.Upgrades do
		local c = card(96, i)
		Theme.label(u.icon, 44, Theme.Heading, Theme.C("Ink"), { Size = UDim2.fromOffset(70, 80), Position = UDim2.fromOffset(10, 8), TextXAlignment = Enum.TextXAlignment.Center }).Parent = c
		local info = Instance.new("Frame")
		info.BackgroundTransparency = 1
		info.Position = UDim2.fromOffset(90, 10)
		info.Size = UDim2.new(1, -280, 1, -20)
		Theme.list(info, false, 2).VerticalAlignment = Enum.VerticalAlignment.Top
		info.Parent = c
		Theme.label(u.name, 22, Theme.Heading, Theme.C("Ink")).Parent = info
		Theme.label(u.description, 15, Theme.Body, Theme.C("InkSoft"), { Size = UDim2.new(1, 0, 0, 40) }).Parent = info
		local owned = state.upgrades[u.id] == true
		local side = Instance.new("Frame")
		side.BackgroundTransparency = 1
		side.AnchorPoint = Vector2.new(1, 0.5)
		side.Position = UDim2.new(1, -10, 0.5, 0)
		side.Size = UDim2.fromOffset(170, 80)
		Theme.list(side, false, 4, Enum.HorizontalAlignment.Center)
		side.Parent = c
		if owned then
			Theme.label("✓ Owned", 20, Theme.Heading, Theme.C("Good"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
		elseif u.unlockLevel > state.level then
			Theme.label("🔒 Reach Lv " .. u.unlockLevel, 17, Theme.Heading, Theme.C("InkSoft"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
		else
			local can = state.coins >= u.cost
			local b = Theme.button("Buy · " .. u.cost .. " 🪙", if can then "Matcha" else "Stone", function()
				buy("upgrade", u.id)
			end, { Size = UDim2.fromOffset(160, 50) })
			b.TextSize = 17
			b.Parent = side
		end
	end
	local note = Theme.label("Bigger shop expansions arrive in a future update. 🏡", 15, Theme.Body, Theme.C("InkSoft"), { LayoutOrder = 999, TextXAlignment = Enum.TextXAlignment.Center })
	note.Parent = body
end

local pendingSettings: any = nil
local function renderSettings(state: any)
	titleLabel.Text = "⚙ Settings"
	local s = pendingSettings or table.clone(state.settings)
	pendingSettings = s
	local function push()
		AudioController.setVolumes(s.music, s.sfx)
		Theme.reducedMotion = s.reducedMotion
		Store.sendSettings(s)
	end
	local function volumeRow(key: string, label: string, order: number)
		local c = card(80, order)
		Theme.label(label, 22, Theme.Heading, Theme.C("Ink"), { Position = UDim2.fromOffset(16, 0), Size = UDim2.new(0, 200, 1, 0) }).Parent = c
		local valueLabel = Theme.label(math.floor(s[key] * 100 + 0.5) .. "%", 22, Theme.Heading, Theme.C("BrownSugar"), {
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -78, 0.5, 0), Size = UDim2.fromOffset(80, 40), TextXAlignment = Enum.TextXAlignment.Center })
		valueLabel.Parent = c
		local function step(d: number)
			s[key] = math.clamp(math.floor((s[key] + d) * 10 + 0.5) / 10, 0, 1)
			valueLabel.Text = math.floor(s[key] * 100 + 0.5) .. "%"
			push()
		end
		Theme.button("−", "Cream", function() step(-0.1) end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -166, 0.5, 0), Size = UDim2.fromOffset(56, 52) }).Parent = c
		Theme.button("+", "Cream", function() step(0.1) end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(56, 52) }).Parent = c
	end
	volumeRow("music", "🎵 Music", 1)
	volumeRow("sfx", "🔔 Sound effects", 2)
	local c = card(80, 3)
	Theme.label("🌙 Reduced motion", 22, Theme.Heading, Theme.C("Ink"), { Position = UDim2.fromOffset(16, 0), Size = UDim2.new(0, 260, 1, 0) }).Parent = c
	local toggle: TextButton
	toggle = Theme.button(if s.reducedMotion then "On" else "Off", if s.reducedMotion then "Matcha" else "Cream", function()
		s.reducedMotion = not s.reducedMotion
		toggle.Text = if s.reducedMotion then "On" else "Off"
		toggle.BackgroundColor3 = Theme.C(if s.reducedMotion then "Matcha" else "Cream")
		push()
	end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(100, 52) })
	toggle.Parent = c
	if state.memoryOnly then
		local warn = Theme.label("⚠ Test mode: saving is off on this server (Studio API access disabled).", 15, Theme.Bold, Theme.C("Warn"), { LayoutOrder = 9 })
		warn.Parent = body
	end
	Theme.label("Boba Brew · Brew happiness, one cup at a time.", 14, Theme.Body, Theme.C("InkSoft"), { LayoutOrder = 10, TextXAlignment = Enum.TextXAlignment.Center }).Parent = body
end

local function render()
	if not currentMenu or not Store.state then
		return
	end
	local y = body.CanvasPosition.Y
	clear()
	if currentMenu == "recipes" then
		renderRecipes(Store.state)
	elseif currentMenu == "upgrades" then
		renderUpgrades(Store.state)
	elseif currentMenu == "settings" then
		renderSettings(Store.state)
	end
	task.defer(function()
		body.CanvasPosition = Vector2.new(0, y)
	end)
end

function Menus.open(name: string)
	if currentMenu == name then
		Menus.close()
		return
	end
	currentMenu = name
	pendingSettings = nil
	modal.Visible = true
	body.CanvasPosition = Vector2.zero
	Theme.pop(modal)
	AudioController.play("ui_open")
	render()
end

function Menus.close()
	currentMenu = nil
	modal.Visible = false
end

function Menus.init(r: Frame, toast: (string, string?) -> ())
	root = r
	toastFn = toast
	modal = Theme.panel({ Name = "Menu", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 780, 1, -30), Visible = false, ZIndex = 10 })
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(780, 520)
	limit.Parent = modal
	Theme.pad(modal, 14)
	titleLabel = Theme.label("", 28, Theme.Heading, Theme.C("Ink"), { Size = UDim2.new(1, -60, 0, 40) })
	titleLabel.Parent = modal
	Theme.button("✕", "Strawberry", Menus.close, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, -2), Size = UDim2.fromOffset(52, 52) }).Parent = modal
	body = Instance.new("ScrollingFrame")
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(0, 56)
	body.Size = UDim2.new(1, 0, 1, -56)
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new()
	body.ScrollBarThickness = 8
	body.ScrollBarImageColor3 = Theme.C("BrownSugar")
	local l = Theme.list(body, false, 10, Enum.HorizontalAlignment.Center)
	l.VerticalAlignment = Enum.VerticalAlignment.Top
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.Parent = body
	body.Parent = modal
	modal.Parent = root
	Store.onChange(function()
		if currentMenu ~= "settings" then
			render()
		end
	end)
end

return Menus
