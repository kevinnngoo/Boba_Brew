--!strict
-- Modal menus: Recipe Book (collection), Upgrades, Settings. One open at a time.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ingredients = require(Shared.Config.Ingredients)
local Recipes = require(Shared.Config.Recipes)
local Economy = require(Shared.Config.Economy)
local Themes = require(Shared.Config.Themes)

local Theme = require(script.Parent.Theme)
local Store = require(script.Parent.Store)
local AudioController = require(script.Parent.AudioController)
local CupPreview = require(script.Parent.CupPreview)
local DevCommands = require(Shared.Logic.DevCommands)
local EconomyLogic = require(Shared.Logic.EconomyLogic)
local Version = require(Shared.Config.Version)

local Menus = {}
local root: Frame
local modal: Frame
local titleLabel: TextLabel
local body: ScrollingFrame
local currentMenu: string? = nil
local toastFn: (string, string?) -> () = function() end

local SHOP_ERRORS = { coins = "Not enough coins yet. Serve a few more drinks!", level = "Reach a higher shop level first!", owned = "You already have this!", max = "Your shop is fully expanded!" }
local BUY_TOASTS = {
	recipe = "📖 New recipe learned! Customers can order it now.",
	upgrade = "🛠 Upgrade bought!",
	theme = "🎨 Your shop has a fresh new look!",
	expand = "🏡 Shop expanded! A second customer can wait in line, and your patio is open.",
}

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
		toastFn(BUY_TOASTS[kind] or "Done!", "Matcha")
		AudioController.play(if kind == "recipe" then "recipe_learned" else "upgrade")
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

local function masteryText(e: any): string?
	local tier = EconomyLogic.masteryTier(Economy, e.made or 0)
	local nextDef = Economy.Mastery[tier + 1]
	local cur = Economy.Mastery[tier]
	if nextDef then
		return (if cur then cur.icon .. " " else "") .. (e.made or 0) .. "/" .. nextDef.made .. " to " .. nextDef.name
	end
	return cur and (cur.icon .. " " .. cur.name .. " master")
end

local function renderRecipes(state: any)
	local known, total = 0, 0
	local order = 0
	for _, tier in Recipes.Tiers do
		-- Section header: name, progress toward the collection, and its reward/title.
		local served, count = 0, 0
		for _, r in Recipes.List do
			if r.tier == tier.id then
				count += 1
				local e = state.recipes[r.id]
				if e and (e.made or 0) > 0 then
					served += 1
				end
			end
		end
		local col = Economy.Collections[tier.id]
		local done = state.collections and state.collections[tier.id]
		order += 1
		local header = Theme.label(string.format("%s %s  ·  %d/%d served", tier.icon, tier.name, served, count)
			.. (if col then (if done then "  ·  ✓ " .. col.title else "  ·  serve all: " .. col.title .. " +" .. col.reward .. " 🪙") else ""),
			18, Theme.Heading, Theme.C(if done then "Good" else "BrownSugar"), { Name = "Section_" .. tier.id, LayoutOrder = order, Size = UDim2.new(1, -16, 0, 30), TextTruncate = Enum.TextTruncate.AtEnd })
		header.Parent = body
		for _, r in Recipes.List do
			if r.tier ~= tier.id then
				continue
			end
			order += 1
			local e = state.recipes[r.id] or {}
			local isKnown = e.learned or e.discovered
			total += 1
			if isKnown then
				known += 1
			end
			local secretHidden = r.hidden and not e.discovered
			local c = card(124, order)
			c.Name = "Recipe_" .. r.id
			CupPreview.thumbnail(c, r, UDim2.fromOffset(100, 108), secretHidden or not isKnown).Position = UDim2.fromOffset(8, 8)
			local info = Instance.new("Frame")
			info.BackgroundTransparency = 1
			info.Position = UDim2.fromOffset(120, 8)
			info.Size = UDim2.new(1, -300, 1, -16)
			Theme.list(info, false, 2).VerticalAlignment = Enum.VerticalAlignment.Top
			info.Parent = c
			local special = state.special == r.id and isKnown
			Theme.label((if special then "⭐ " else "") .. (if secretHidden then "??? Secret Recipe" else r.name), 22, Theme.Heading, Theme.C("Ink"), { TextTruncate = Enum.TextTruncate.AtEnd }).Parent = info
			if secretHidden then
				Theme.label("Hint: " .. r.hint, 15, Theme.Body, Theme.C("BrownSugar"), { Size = UDim2.new(1, 0, 0, 40) }).Parent = info
				Theme.label("Experiment at your stations" .. (if r.unlockLevel > state.level then " (from Lv " .. r.unlockLevel .. ")" else "") .. ". Seal the right combo to discover it!", 13, Theme.Body, Theme.C("InkSoft"), { Size = UDim2.new(1, 0, 0, 34) }).Parent = info
			else
				Theme.label(ingredientLine(r), 15, Theme.Bold, Theme.C("BrownSugar")).Parent = info
				Theme.label(if special then "Today's special: +" .. math.floor(Economy.DailySpecial.coinBonus * 100 + 0.5) .. "% coins and XP!" else r.description, 14, Theme.Body,
					Theme.C(if special then "BrownSugar" else "InkSoft"), { Size = UDim2.new(1, 0, 0, 36) }).Parent = info
			end
			local side = Instance.new("Frame")
			side.BackgroundTransparency = 1
			side.AnchorPoint = Vector2.new(1, 0.5)
			side.Position = UDim2.new(1, -10, 0.5, 0)
			side.Size = UDim2.fromOffset(170, 108)
			Theme.list(side, false, 2, Enum.HorizontalAlignment.Center)
			side.Parent = c
			local function sideLabel(text: string, size: number, font: Enum.Font, color: string, name: string?)
				Theme.label(text, size, font, Theme.C(color), { Name = name or "Line", TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd }).Parent = side
			end
			if isKnown then
				local stars = string.rep("★", e.best or 0) .. string.rep("☆", 3 - (e.best or 0))
				sideLabel(stars, 22, Theme.Heading, "Gold")
				sideLabel("Made " .. (e.made or 0) .. "×  ·  Perfect " .. (e.perfect or 0), 13, Theme.Bold, "InkSoft", "Counts")
				sideLabel(masteryText(e) or "", 13, Theme.Bold, "BrownSugar", "Mastery")
				if e.bestTime then
					sideLabel("⏱ Best " .. e.bestTime .. "s", 13, Theme.Bold, "InkSoft", "BestTime")
				end
			elseif r.hidden then
				sideLabel("🔍 Secret", 18, Theme.Heading, "Taro")
			elseif r.unlockLevel > state.level then
				sideLabel("🔒 Reach Lv " .. r.unlockLevel, 17, Theme.Heading, "InkSoft")
				sideLabel("then " .. r.unlockCost .. " 🪙", 15, Theme.Bold, "InkSoft")
			else
				local can = state.coins >= r.unlockCost
				local b = Theme.button("Learn · " .. r.unlockCost .. " 🪙", if can then "Matcha" else "Stone", function()
					buy("recipe", r.id)
				end, { Size = UDim2.fromOffset(160, 50) })
				b.TextSize = 17
				b.Parent = side
				if not can then
					sideLabel("Need " .. (r.unlockCost - state.coins) .. " more", 13, Theme.Body, "InkSoft")
				end
			end
		end
	end
	titleLabel.Text = string.format("📖 Recipe Book  (%d/%d)", known, total)
end

local function renderUpgrades(state: any)
	titleLabel.Text = "🛠 Shop Upgrades"
	-- Shop expansion: the big savings goal.
	local nextTier = Economy.ShopTiers[(state.shopTier or 1) + 1]
	do
		local c = card(110, 0)
		c.BackgroundColor3 = Theme.C("Taro")
		Theme.label("🏡", 44, Theme.Heading, Theme.C("Ink"), { Size = UDim2.fromOffset(70, 90), Position = UDim2.fromOffset(10, 8), TextXAlignment = Enum.TextXAlignment.Center }).Parent = c
		local info = Instance.new("Frame")
		info.BackgroundTransparency = 1
		info.Position = UDim2.fromOffset(90, 10)
		info.Size = UDim2.new(1, -280, 1, -20)
		Theme.list(info, false, 2).VerticalAlignment = Enum.VerticalAlignment.Top
		info.Parent = c
		local current = Economy.ShopTiers[state.shopTier or 1]
		if nextTier then
			Theme.label("Expand: " .. nextTier.name, 22, Theme.Heading, Theme.C("Ink")).Parent = info
			Theme.label(nextTier.description, 15, Theme.Body, Theme.C("Ink"), { Size = UDim2.new(1, 0, 0, 40) }).Parent = info
		else
			Theme.label(current.name, 22, Theme.Heading, Theme.C("Ink")).Parent = info
			Theme.label("Fully expanded for now. More tiers are coming in future updates!", 15, Theme.Body, Theme.C("Ink"), { Size = UDim2.new(1, 0, 0, 40) }).Parent = info
		end
		local side = Instance.new("Frame")
		side.BackgroundTransparency = 1
		side.AnchorPoint = Vector2.new(1, 0.5)
		side.Position = UDim2.new(1, -10, 0.5, 0)
		side.Size = UDim2.fromOffset(170, 90)
		Theme.list(side, false, 4, Enum.HorizontalAlignment.Center)
		side.Parent = c
		if not nextTier then
			Theme.label("✓ Tier " .. current.tier, 20, Theme.Heading, Theme.C("Ink"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
		elseif nextTier.unlockLevel > state.level then
			Theme.label("🔒 Reach Lv " .. nextTier.unlockLevel, 17, Theme.Heading, Theme.C("Ink"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
			Theme.label("then " .. nextTier.cost .. " 🪙", 15, Theme.Bold, Theme.C("Ink"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
		else
			local can = state.coins >= nextTier.cost
			local b = Theme.button("Expand · " .. nextTier.cost .. " 🪙", if can then "Matcha" else "Stone", function()
				buy("expand", "next")
			end, { Size = UDim2.fromOffset(160, 50) })
			b.TextSize = 17
			b.Parent = side
			if not can then
				Theme.label(string.format("Saving: %d / %d", state.coins, nextTier.cost), 13, Theme.Bold, Theme.C("Ink"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
			end
		end
	end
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

local function renderThemes(state: any)
	titleLabel.Text = "🎨 Decorate: Shop Themes"
	local roles = { { "wall", "Walls" }, { "floor", "Floor" }, { "trim", "Trim" }, { "roof", "Roof" }, { "accent", "Accent" } }
	for i, t in Themes.List do
		local c = card(112, i)
		local info = Instance.new("Frame")
		info.BackgroundTransparency = 1
		info.Position = UDim2.fromOffset(14, 8)
		info.Size = UDim2.new(1, -200, 1, -16)
		Theme.list(info, false, 4).VerticalAlignment = Enum.VerticalAlignment.Top
		info.Parent = c
		Theme.label(t.name, 22, Theme.Heading, Theme.C("Ink")).Parent = info
		Theme.label(t.description, 14, Theme.Body, Theme.C("InkSoft")).Parent = info
		local swatches = Instance.new("Frame")
		swatches.BackgroundTransparency = 1
		swatches.Size = UDim2.new(1, 0, 0, 36)
		Theme.list(swatches, true, 6)
		swatches.Parent = info
		for j, role in roles do
			local hex = (t.colors :: any)[role[1]] or "#F4B8C8"
			local sw = Instance.new("TextLabel")
			sw.Size = UDim2.fromOffset(62, 32)
			sw.BackgroundColor3 = Theme.C(hex)
			sw.Text = role[2]
			sw.Font = Theme.Bold
			sw.TextSize = 11
			sw.TextColor3 = Theme.C("Ink")
			sw.LayoutOrder = j
			Theme.corner(sw, 8)
			Theme.stroke(sw, Theme.C("BrownSugar"), 1)
			sw.Parent = swatches
		end
		local side = Instance.new("Frame")
		side.BackgroundTransparency = 1
		side.AnchorPoint = Vector2.new(1, 0.5)
		side.Position = UDim2.new(1, -10, 0.5, 0)
		side.Size = UDim2.fromOffset(170, 90)
		Theme.list(side, false, 4, Enum.HorizontalAlignment.Center)
		side.Parent = c
		local owned = t.cost == 0 or (state.ownedCosmetics and state.ownedCosmetics[t.id])
		if state.theme == t.id then
			Theme.label("✓ In use", 20, Theme.Heading, Theme.C("Good"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
		elseif owned then
			Theme.button("Use theme", "Cream", function()
				buy("theme", t.id)
			end, { Size = UDim2.fromOffset(160, 50) }).Parent = side
		elseif t.unlockLevel > state.level then
			Theme.label("🔒 Reach Lv " .. t.unlockLevel, 17, Theme.Heading, Theme.C("InkSoft"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
			Theme.label("then " .. t.cost .. " 🪙", 15, Theme.Bold, Theme.C("InkSoft"), { TextXAlignment = Enum.TextXAlignment.Center }).Parent = side
		else
			local can = state.coins >= t.cost
			local b = Theme.button("Buy · " .. t.cost .. " 🪙", if can then "Matcha" else "Stone", function()
				buy("theme", t.id)
			end, { Size = UDim2.fromOffset(160, 50) })
			b.TextSize = 17
			b.Parent = side
		end
	end
	Theme.label("Themes recolor your walls, floor, trim, roof and awning. Buy once, switch anytime for free.", 14, Theme.Body, Theme.C("InkSoft"), { LayoutOrder = 999, TextXAlignment = Enum.TextXAlignment.Center }).Parent = body
end

local pendingSettings: any = nil
local function renderSettings(state: any)
	titleLabel.Text = "⚙ Settings"
	local s = pendingSettings or table.clone(state.settings)
	pendingSettings = s
	local function push()
		AudioController.setVolumes(s.music, s.sfx, s.ambience or 0.7)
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
	s.ambience = s.ambience or 0.7
	volumeRow("music", "🎵 Music", 1)
	volumeRow("sfx", "🔔 Sound effects", 2)
	volumeRow("ambience", "🌧 Ambience", 3)
	local c = card(80, 4)
	Theme.label("🌙 Reduced motion", 22, Theme.Heading, Theme.C("Ink"), { Position = UDim2.fromOffset(16, 0), Size = UDim2.new(0, 260, 1, 0) }).Parent = c
	local toggle: TextButton
	toggle = Theme.button(if s.reducedMotion then "On" else "Off", if s.reducedMotion then "Matcha" else "Cream", function()
		s.reducedMotion = not s.reducedMotion
		toggle.Text = if s.reducedMotion then "On" else "Off"
		toggle.BackgroundColor3 = Theme.C(if s.reducedMotion then "Matcha" else "Cream")
		push()
	end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(100, 52) })
	toggle.Parent = c
	-- The tutorial's skip lives here (not on screen) so the first minute shows one thing at a time.
	if state.tutorial and not state.tutorial.done then
		local t = card(80, 5)
		Theme.label("🎓 Tutorial", 22, Theme.Heading, Theme.C("Ink"), { Position = UDim2.fromOffset(16, 0), Size = UDim2.new(0, 200, 1, 0) }).Parent = t
		Theme.button("Skip tutorial", "Cream", function()
			Store.tutorial("skip")
			Menus.close()
		end, { Name = "SkipTutorial", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(170, 52) }).Parent = t
	end
	if state.memoryOnly then
		local warn = Theme.label("⚠ Test mode: saving is off on this server (Studio API access disabled).", 15, Theme.Bold, Theme.C("Warn"), { LayoutOrder = 9 })
		warn.Parent = body
	end
	Theme.label(Version.GameName .. " · Brew happiness, one cup at a time.", 14, Theme.Body, Theme.C("InkSoft"), { LayoutOrder = 10, TextXAlignment = Enum.TextXAlignment.Center }).Parent = body
	Theme.label("Version " .. Version.Version .. " (" .. Version.Channel .. ")", 13, Theme.Bold, Theme.C("InkSoft"), { Name = "VersionLabel", LayoutOrder = 11, TextXAlignment = Enum.TextXAlignment.Center }).Parent = body

	-- Studio test tools: the server only creates this remote inside Roblox Studio.
	local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("BobaRemotes")
	local dev = remotes and remotes:FindFirstChild("Dev") :: RemoteFunction?
	if dev then
		Theme.label("🧪 Studio test tools (never shown in the live game)", 18, Theme.Heading, Theme.C("BrownSugar"), { LayoutOrder = 20 }).Parent = body
		local box = card(124, 21)
		Theme.pad(box, 10)
		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(160, 46)
		grid.CellPadding = UDim2.fromOffset(8, 8)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = box
		for i, c in DevCommands.List do
			local armed = false
			local b: TextButton
			b = Theme.button(c.label, if c.id == "reset" then "Strawberry" else "Cream", function()
				if c.id == "reset" and not armed then
					armed = true
					b.Text = "Tap again to wipe"
					return
				end
				armed = false
				b.Text = c.label
				local ok, msg = dev:InvokeServer(c.id)
				toastFn(msg or (if ok then "Done" else "Failed"), if ok then "Matcha" else "Strawberry")
			end, { LayoutOrder = i })
			b.TextSize = 16
			b.Parent = box
		end
	end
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
	elseif currentMenu == "themes" then
		renderThemes(Store.state)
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
	AudioController.play(if name == "recipes" then "book_open" else "ui_open")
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
