--!strict
-- Station prompts (owner-only), serving at the counter, and the bouncing "Next" marker.
local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Recipes = require(Shared.Config.Recipes)
local Guide = require(Shared.Logic.Guide)

local Theme = require(script.Parent.Theme)
local Store = require(script.Parent.Store)
local AudioController = require(script.Parent.AudioController)
local StationPanel = require(script.Parent.StationPanel)
local HUD = require(script.Parent.HUD)
local GuideTrail = require(script.Parent.GuideTrail)
local Menus = require(script.Parent.Menus)

local WorldInteraction = {}
local marker: BillboardGui
local markerLabel: TextLabel

local function myPlotId(): number?
	return Store.state and Store.state.plotId
end

local function refreshPrompts()
	local mine = myPlotId()
	for _, part in CollectionService:GetTagged("BobaStation") do
		local prompt = part:FindFirstChild("StationPrompt") :: ProximityPrompt?
		if prompt then
			-- Visitors can walk through other shops, but only owners can use the stations.
			prompt.Enabled = mine ~= nil and part:GetAttribute("PlotId") == mine
		end
	end
end

local function stationPart(station: string): BasePart?
	local mine = myPlotId()
	for _, part in CollectionService:GetTagged("BobaStation") do
		if part:GetAttribute("PlotId") == mine and part:GetAttribute("Station") == station then
			return part :: BasePart
		end
	end
	return nil
end

local function updateMarker(state: any)
	local recipe = state.order and Recipes.ById[state.order.recipeId]
	local nextSt = Guide.nextStation(recipe, state.order, state.drink)
	if not nextSt and state.drink.sealed then
		nextSt = nil
	end
	local part = nextSt and stationPart(nextSt)
	-- Floor trail only for the very first drink; the ring stays as a gentle cue afterwards.
	local firstDrink = not state.tutorial.done and ((state.stats and state.stats.served) or 0) == 0
	GuideTrail.setTarget(part, firstDrink)
	-- The marker hangs on an upright anchor above the station's real top (not the part itself,
	-- whose local "up" is sideways for cylinders).
	marker.Adornee = if part then GuideTrail.anchor() else nil
	marker.Enabled = part ~= nil
	if nextSt then
		markerLabel.Text = HUD.stationName(nextSt)
	end
end

local function serve()
	local s = Store.state
	if not s then
		return
	end
	if not s.order then
		HUD.toast("No customer yet. They're on the way! ☕")
		return
	end
	if not s.drink.sealed then
		local nextSt = Guide.nextStation(Recipes.ById[s.order.recipeId], s.order, s.drink)
		HUD.toast("Finish and seal the drink first! Next stop: " .. HUD.stationName(nextSt or "Brewer"))
		AudioController.play("gentle_oops")
		return
	end
	local ok, err = Store.act("serve")
	if not ok then
		HUD.toast(if err == "no_customer" then "Your customer is still walking over!" elseif err == "too_far" then "Get closer to the counter!" else "Couldn't serve right now.")
	end
end

function WorldInteraction.init(_root: Instance)
	GuideTrail.init()
	marker = Instance.new("BillboardGui")
	marker.Name = "NextMarker"
	marker.Size = UDim2.fromOffset(190, 84)
	marker.StudsOffsetWorldSpace = Vector3.new(0, 2.5, 0)
	marker.AlwaysOnTop = true
	marker.MaxDistance = 120
	marker.Enabled = false
	-- Gold pill with the station's name + a big arrow (Figma "P2 · First order").
	local pillFrame = Instance.new("Frame")
	pillFrame.Name = "Pill"
	pillFrame.AnchorPoint = Vector2.new(0.5, 0)
	pillFrame.Position = UDim2.fromScale(0.5, 0)
	pillFrame.Size = UDim2.new(1, -10, 0, 38)
	pillFrame.BackgroundColor3 = Theme.C("Gold")
	Theme.corner(pillFrame, 19)
	local ps = Theme.stroke(pillFrame, Theme.C("CreamLight"), 3)
	ps.Transparency = 0
	pillFrame.Parent = marker
	markerLabel = Theme.label("", 20, Theme.Heading, Theme.C("Ink"), { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextScaled = true })
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 6), UDim.new(0, 6)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
	pad.Parent = markerLabel
	markerLabel.Parent = pillFrame
	local arrow = Theme.label("▼", 40, Theme.Heading, Theme.C("Gold"), { Name = "Arrow", Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 46), TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.2, TextStrokeColor3 = Theme.C("BrownSugar") })
	arrow.Parent = marker
	marker.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	TweenService:Create(marker, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { StudsOffsetWorldSpace = Vector3.new(0, 3.3, 0) }):Play()

	CollectionService:GetInstanceAddedSignal("BobaStation"):Connect(refreshPrompts)
	Store.onChange(function(state)
		refreshPrompts()
		updateMarker(state)
		WorldInteraction.updateSpecials(state)
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name == "PlazaPrompt" then
			-- Plaza buildings open the matching menu (market, library, showroom, equipment).
			local menu = (prompt.Parent :: Instance):GetAttribute("Menu")
			if typeof(menu) == "string" then
				StationPanel.close()
				Menus.open(menu)
			end
			return
		end
		if prompt.Name ~= "StationPrompt" then
			return
		end
		local part = prompt.Parent :: BasePart
		if part:GetAttribute("PlotId") ~= myPlotId() then
			return
		end
		local station = part:GetAttribute("Station") :: string
		if station == "Counter" then
			serve()
		else
			StationPanel.open(station, part)
		end
	end)
end

-- The plaza chalkboard shows YOUR café's daily special (each player sees their own).
function WorldInteraction.updateSpecials(state: any)
	local r = state.special and Recipes.ById[state.special]
	for _, slate in CollectionService:GetTagged("BobaSpecialsBoard") do
		local gui = slate:FindFirstChild("Specials")
		local body = gui and gui:FindFirstChild("Body") :: TextLabel?
		if body then
			body.Text = "⭐ Today's Special\n" .. (if r then r.name .. "\n+coins & XP at your café today!" else "Check your café's menu board!")
		end
	end
end

return WorldInteraction
