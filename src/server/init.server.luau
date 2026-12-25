--!strict
-- Boba Brew server bootstrap: create remotes, then Init all services, then Start them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage:WaitForChild("Shared").Net)
Net.setupServer()

local Services = script.Services
local order = { "PlayerDataService", "WorldService", "AtmosphereService", "BobaAnalytics", "CustomerService", "OrderService", "FurnitureService", "EmployeeService", "EventService", "PlazaService", "PurchaseService", "DevService" }
local loaded = {}
for _, name in order do
	loaded[name] = require(Services[name]) :: any
end
for _, name in order do
	loaded[name].Init()
end
for _, name in order do
	loaded[name].Start()
end
print("[Boba Barista] server ready")
