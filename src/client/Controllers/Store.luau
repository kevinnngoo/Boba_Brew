--!strict
-- Client mirror of server state + helpers to call the server. Never authoritative.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared.Net)

local Store = {}
Store.state = nil :: any
local listeners: { (any) -> () } = {}
local fxListeners: { (string, any) -> () } = {}

function Store.onChange(fn: (any) -> ())
	table.insert(listeners, fn)
	if Store.state then
		task.spawn(fn, Store.state)
	end
end

function Store.onFx(fn: (string, any) -> ())
	table.insert(fxListeners, fn)
end

local function apply(state: any)
	Store.state = state
	for _, fn in listeners do
		task.spawn(fn, state)
	end
end
Store._apply = apply -- used by headless layout tests
function Store._fx(kind: string, payload: any) -- used by headless smoke tests
	for _, fn in fxListeners do
		task.spawn(fn, kind, payload)
	end
end

function Store.init()
	Net.event(Net.Events.State).OnClientEvent:Connect(apply)
	Net.event(Net.Events.Fx).OnClientEvent:Connect(function(kind, payload)
		for _, fn in fxListeners do
			task.spawn(fn, kind, payload)
		end
	end)
	Net.event(Net.Events.State):FireServer() -- request initial state
end

function Store.act(action: string, arg: any?): (boolean, string?)
	local ok, res, err = pcall(function()
		return Net.func(Net.Functions.Act):InvokeServer(action, arg)
	end)
	if not ok then
		return false, "network"
	end
	return res, err
end

function Store.shop(kind: string, id: string): (boolean, string?)
	local ok, res, err = pcall(function()
		return Net.func(Net.Functions.Shop):InvokeServer(kind, id)
	end)
	if not ok then
		return false, "network"
	end
	return res, err
end

-- Café decorating: ("buy", id) ("place", id, x, z, r) ("move", index, x, z, r) ("store", index)
-- ("finish", kind, id) ("name", text). Returns (ok, err).
function Store.decor(action: string, a: any?, b: any?, c: any?, d: any?): (boolean, string?)
	local ok, res, err = pcall(function()
		return Net.func(Net.Functions.Decor):InvokeServer(action, a, b, c, d)
	end)
	if not ok then
		return false, "network"
	end
	return res, err
end

function Store.sendSettings(settings: any)
	Net.event(Net.Events.Settings):FireServer(settings)
end

function Store.tutorial(msg: string)
	Net.event(Net.Events.Tutorial):FireServer(msg)
end

return Store
