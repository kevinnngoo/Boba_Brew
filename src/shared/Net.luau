--!strict
-- Remote definitions. The server creates them; clients wait for them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = {}

Net.Events = {
	State = "State", -- server -> client: full player state snapshot
	Fx = "Fx", -- server -> client: one-shot feedback (serve result, discovery, level up...)
	Settings = "Settings", -- client -> server: volume/motion settings
	Tutorial = "Tutorial", -- client -> server: "skip" | "ack:<step>"
}
Net.Functions = {
	Act = "Act", -- client -> server: drink preparation action, returns (ok, err)
	Shop = "Shop", -- client -> server: ("upgrade"|"recipe", id) returns (ok, err)
	Decor = "Decor", -- client -> server: café decorating (buy/place/move/store/finish/name), returns (ok, err)
}

local FOLDER = "BobaRemotes"

function Net.setupServer()
	assert(RunService:IsServer())
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	for name in Net.Events do
		local e = Instance.new("RemoteEvent")
		e.Name = name
		e.Parent = folder
	end
	for name in Net.Functions do
		local f = Instance.new("RemoteFunction")
		f.Name = name
		f.Parent = folder
	end
	folder.Parent = ReplicatedStorage
end

function Net.event(name: string): RemoteEvent
	return ReplicatedStorage:WaitForChild(FOLDER):WaitForChild(name) :: RemoteEvent
end

function Net.func(name: string): RemoteFunction
	return ReplicatedStorage:WaitForChild(FOLDER):WaitForChild(name) :: RemoteFunction
end

return Net
