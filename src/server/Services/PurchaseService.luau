--!strict
-- Cosmetic-only monetization scaffold. DISABLED by FeatureFlags.Monetization.
-- No product IDs are configured: add them to Config/Products only after you approve pricing.
-- Receipts are idempotent: each PurchaseId is recorded in the player's save before granting
-- is acknowledged, so retries from Roblox never double-grant.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local FeatureFlags = require(Shared.Config.FeatureFlags)
local DataSchema = require(Shared.Logic.DataSchema)
local Services = script.Parent
local PlayerDataService = require(Services.PlayerDataService)

local PurchaseService = {}

-- [productId] = { cosmetic = "theme_strawberry_cafe" }. Intentionally empty.
local Products: { [number]: { cosmetic: string } } = {}

local function processReceipt(info: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local data = player and PlayerDataService.get(player)
	if not player or not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(info.PurchaseId)
	if data.receipts[purchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted -- already granted earlier
	end
	local product = Products[info.ProductId]
	if not product then
		warn("[Purchase] unknown product", info.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	data.cosmetics.owned[product.cosmetic] = true
	data.receipts[purchaseId] = os.time()
	DataSchema.trimReceipts(data.receipts, 100)
	if not PlayerDataService.saveNow(player) then
		-- roll back so a retry grants cleanly
		data.receipts[purchaseId] = nil
		data.cosmetics.owned[product.cosmetic] = nil
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function PurchaseService.Init() end

function PurchaseService.Start()
	if not FeatureFlags.Monetization then
		return
	end
	MarketplaceService.ProcessReceipt = processReceipt
end

return PurchaseService
