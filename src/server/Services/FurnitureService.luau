--!strict
-- Café decorating (0.6.0): buy furniture into storage, place / move / rotate / store it in your
-- own shop, pick floor / wall / apron finishes, and name the café. Rules are in
-- Logic/FurnitureLogic (pure, unit-tested, also used by the client's preview); this service adds
-- the remote, ownership (you can only ever edit the shop you own), rate limits, coins, saving,
-- and Roblox text filtering for the café name.
local Players = game:GetService("Players")
local TextService = game:GetService("TextService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared.Net)
local Cups = require(Shared.Config.Cups)
local Furniture = require(Shared.Config.Furniture)
local CafeLayout = require(Shared.Config.CafeLayout)
local FurnitureLogic = require(Shared.Logic.FurnitureLogic)
local RateLimiter = require(Shared.Logic.RateLimiter)
local Util = require(Shared.Util)

local Services = script.Parent
local PlayerDataService = require(Services.PlayerDataService)
local WorldService = require(Services.WorldService)
local OrderService = require(Services.OrderService)
local AtmosphereService = require(Services.AtmosphereService)
local BobaAnalytics = require(Services.BobaAnalytics)

local FurnitureService = {}
local limiter = RateLimiter.new(8, 4) -- burst 8, then 4 edits per second
local lastRename: { [Player]: number } = {}

-- Roblox text filter for text other players will see. Returns the filtered string, or nil if the
-- filter is unavailable (then nothing custom is shown — never unfiltered text).
function FurnitureService.filter(player: Player, text: string): string?
	local ok, out = pcall(function()
		local result = TextService:FilterStringAsync(text, player.UserId, Enum.TextFilterContext.PublicChat)
		return result:GetNonChatStringForBroadcastAsync()
	end)
	if ok and typeof(out) == "string" then
		return out
	end
	return nil
end

local function defaultName(player: Player): string
	return player.DisplayName .. "'s Boba"
end

-- Sign text: the filtered café name, or the default when unset/filtered/unavailable.
local function applyName(player: Player, plot: any, raw: string)
	local shown = nil
	if raw ~= "" then
		local f = FurnitureService.filter(player, raw)
		if f and not f:find("#") then
			shown = f
		end
	end
	plot.sign.Text = shown or defaultName(player)
	plot.model:SetAttribute("CafeName", shown or "")
end

local function rebuild(plot: any, data: any)
	WorldService.buildFurniture(plot, data.furniture.placed, data.shopTier)
end

-- Apron: one thin part welded to the barista's torso, coloured from the chosen finish.
function FurnitureService.applyApron(player: Player, apronId: string)
	local char = player.Character
	if not char then
		return
	end
	local old = char:FindFirstChild("BobaApron")
	if old then
		old:Destroy()
	end
	local opt = Furniture.FinishById.apron[apronId]
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not opt or not opt.color or not torso or not torso:IsA("BasePart") then
		return
	end
	local apron = Instance.new("Part")
	apron.Name = "BobaApron"
	apron.Size = Vector3.new(1.6, 1.7, 0.1)
	apron.Color = Util.color(opt.color)
	apron.Material = Enum.Material.Fabric
	apron.CanCollide = false
	apron.CanQuery = false
	apron.CanTouch = false
	apron.Massless = true
	apron.CFrame = torso.CFrame * CFrame.new(0, -0.35, -(torso.Size.Z / 2 + 0.05))
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = torso
	weld.Part1 = apron
	weld.Parent = apron
	apron.Parent = char
end

local function onJoin(player: Player, plot: any, data: any)
	data.furniture = FurnitureLogic.sanitize(Furniture, CafeLayout, data.furniture)
	for _, kind in { "floor", "wall", "apron" } do
		if typeof(data.finish[kind]) ~= "string" or not Furniture.FinishById[kind][data.finish[kind]] then
			data.finish[kind] = Furniture.Finishes[kind][1].id
		end
	end
	if typeof(data.cafeName) ~= "string" or not FurnitureLogic.cleanName(Furniture, data.cafeName) then
		data.cafeName = ""
	end
	rebuild(plot, data)
	task.spawn(applyName, player, plot, data.cafeName) -- filtering yields
	player.CharacterAdded:Connect(function()
		task.wait(0.5)
		FurnitureService.applyApron(player, data.finish.apron)
	end)
	if player.Character then
		FurnitureService.applyApron(player, data.finish.apron)
	end
end

local function num(v: any): boolean
	return typeof(v) == "number" and v == v and math.abs(v) < 1e4
end

-- Remote handler. Every action is checked against the caller's own save and own shop.
local function handle(player: Player, action: any, a: any, b: any, c: any, d: any): (boolean, string?)
	if typeof(action) ~= "string" then
		return false, "bad_request"
	end
	if not limiter:allow(player) then
		return false, "slow_down"
	end
	local data = PlayerDataService.get(player)
	local plot = WorldService.get(player)
	local s = OrderService.getSession(player)
	if not data or not plot or not s then
		return false, "not_ready"
	end
	local fur = data.furniture
	if action == "buy" then
		local item = typeof(a) == "string" and Furniture.ById[a]
		if not item then
			return false, "bad_request"
		end
		if s:level() < item.unlockLevel then
			return false, "locked"
		end
		if (fur.owned[a] or 0) >= Furniture.MaxOwnedEach then
			return false, "max_owned"
		end
		if data.coins < item.price then
			return false, "not_enough_coins"
		end
		data.coins -= item.price
		fur.owned[a] = (fur.owned[a] or 0) + 1
		BobaAnalytics.event(player, "FurnitureBought", item.price, { item = a })
	elseif action == "place" then
		if typeof(a) ~= "string" or not Furniture.ById[a] or not num(b) or not num(c) or not num(d) then
			return false, "bad_request"
		end
		if FurnitureLogic.inStorage(fur.owned, fur.placed, a) <= 0 then
			return false, "none_in_storage"
		end
		if #fur.placed >= Furniture.MaxPlaced then
			return false, "cafe_full"
		end
		local p = { id = a, x = b, z = c, r = d }
		local ok, why = FurnitureLogic.canPlace(Furniture, CafeLayout, fur.placed, p)
		if not ok then
			return false, why
		end
		table.insert(fur.placed, p)
		rebuild(plot, data)
	elseif action == "move" then
		local p = num(a) and fur.placed[a]
		if not p or not num(b) or not num(c) or not num(d) then
			return false, "bad_request"
		end
		local q = { id = p.id, x = b, z = c, r = d }
		local ok, why = FurnitureLogic.canPlace(Furniture, CafeLayout, fur.placed, q, a)
		if not ok then
			return false, why
		end
		fur.placed[a] = q
		rebuild(plot, data)
	elseif action == "store" then
		if not (num(a) and fur.placed[a]) then
			return false, "bad_request"
		end
		table.remove(fur.placed, a)
		rebuild(plot, data)
	elseif action == "finish" then
		local opts = typeof(a) == "string" and Furniture.FinishById[a]
		if not opts or typeof(b) ~= "string" or not opts[b] then
			return false, "bad_request"
		end
		data.finish[a] = b
		if a == "apron" then
			FurnitureService.applyApron(player, b)
		else
			WorldService.applyCosmetics(plot, data.upgrades, data.shopTier, data.cosmetics.equipped.theme, data.finish)
		end
	elseif action == "name" then
		local now = os.clock()
		if lastRename[player] and now - lastRename[player] < Furniture.Name.cooldown then
			return false, "rename_cooldown"
		end
		if a == "" then
			data.cafeName = ""
		else
			local clean, why = FurnitureLogic.cleanName(Furniture, a)
			if not clean then
				return false, "name_" .. tostring(why)
			end
			local filtered = FurnitureService.filter(player, clean)
			if not filtered then
				return false, "filter_unavailable"
			end
			if filtered:find("#") then
				return false, "name_filtered"
			end
			data.cafeName = clean
		end
		lastRename[player] = now
		applyName(player, plot, data.cafeName)
	elseif action == "cupbuy" or action == "cup" then
		-- 0.7.2 cup designs: buy with coins (journal gifts can't be bought), or wear one you own.
		local design = typeof(a) == "string" and Cups.ById[a]
		if not design then
			return false, "bad_request"
		end
		data.cups = data.cups or { owned = { plain = true }, equipped = "plain" }
		if action == "cupbuy" then
			if data.cups.owned[a] then
				return false, "owned"
			end
			if design.from or not design.price then
				return false, "gift_only"
			end
			if s:level() < (design.level or 1) then
				return false, "locked"
			end
			if data.coins < design.price then
				return false, "not_enough_coins"
			end
			data.coins -= design.price
			data.cups.owned[a] = true
			BobaAnalytics.event(player, "CupBought", design.price, { cup = a })
		elseif not data.cups.owned[a] then
			return false, "not_owned"
		end
		data.cups.equipped = a -- buying wears it right away
		OrderService.refresh(player) -- re-dress the cup in hand
	else
		return false, "bad_request"
	end
	PlayerDataService.markDirty(player)
	OrderService.pushState(player)
	return true, nil
end

-- Decorating counts as café activity for the staff anti-AFK window.
function FurnitureService.handle(player: Player, action: any, a: any, b: any, c: any, d: any): (boolean, string?)
	local ok, err = handle(player, action, a, b, c, d)
	if ok then
		OrderService.touch(player)
	end
	return ok, err
end

function FurnitureService.Init() end

function FurnitureService.Start()
	table.insert(OrderService.joinHooks, onJoin)
	WorldService.onFurnitureBuilt = AtmosphereService.track -- furniture lamps glow brighter at night
	Net.func(Net.Functions.Decor).OnServerInvoke = FurnitureService.handle
	Players.PlayerRemoving:Connect(function(player)
		limiter:forget(player)
		lastRename[player] = nil
	end)
end

return FurnitureService
