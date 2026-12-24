--!strict
-- Boba Brew client bootstrap.
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")

local Controllers = script.Controllers
local Store = require(Controllers.Store)
local AudioController = require(Controllers.AudioController)
local HUD = require(Controllers.HUD)
local StationPanel = require(Controllers.StationPanel)
local Menus = require(Controllers.Menus)
local WorldInteraction = require(Controllers.WorldInteraction)
local Atmosphere = require(Controllers.Atmosphere)

-- The backpack is unused; hiding it frees the bottom of the screen on mobile.
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	-- The player list would cover the coin/level pills; shop signs show who owns which shop.
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
end)

AudioController.init()
local root = HUD.init()
StationPanel.init(root, HUD.toast)
Menus.init(root, HUD.toast)
WorldInteraction.init(root)
Atmosphere.init()

HUD.addMenuButton("📖", "Recipes", "Cream", function()
	StationPanel.close()
	Menus.open("recipes")
end)
HUD.addMenuButton("🛠", "Upgrades", "Matcha", function()
	StationPanel.close()
	Menus.open("upgrades")
end)
HUD.addMenuButton("🎨", "Decorate", "Strawberry", function()
	StationPanel.close()
	Menus.open("themes")
end)
HUD.addMenuButton("📔", "Journal", "Gold", function()
	StationPanel.close()
	Menus.open("journal")
end)
HUD.addMenuButton("⚙", "Settings", "Taro", function()
	Menus.open("settings")
end)

local panel = root:WaitForChild("StationPanel") :: Frame
-- Switching between the compact Brewer sheet and a full panel changes its size.
panel:GetPropertyChangedSignal("Size"):Connect(function()
	HUD._layout()
end)
panel:GetPropertyChangedSignal("Visible"):Connect(function()
	HUD.setStationOpen(panel.Visible)
	if panel.Visible then
		Menus.close()
	end
end)

Store.init()
local _ = Players
