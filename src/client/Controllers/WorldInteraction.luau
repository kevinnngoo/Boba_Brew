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
	marker.Adornee = part
	marker.Enabled = part ~= nil
	if nextSt then
		markerLabel.Text = "▼\nNext: " .. HUD.stationName(nextSt)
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
	marker = Instance.new("BillboardGui")
	marker.Name = "NextMarker"
	marker.Size = UDim2.fromOffset(150, 70)
	marker.StudsOffsetWorldSpace = Vector3.new(0, 5, 0)
	marker.AlwaysOnTop = true
	marker.MaxDistance = 120
	marker.Enabled = false
	markerLabel = Theme.label("▼", 20, Theme.Heading, Theme.C("BrownSugar"), { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.4, TextStrokeColor3 = Theme.C("CreamLight") })
	markerLabel.Parent = marker
	marker.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	TweenService:Create(marker, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { StudsOffsetWorldSpace = Vector3.new(0, 6, 0) }):Play()

	CollectionService:GetInstanceAddedSignal("BobaStation"):Connect(refreshPrompts)
	Store.onChange(function(state)
		refreshPrompts()
		updateMarker(state)
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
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

return WorldInteraction
