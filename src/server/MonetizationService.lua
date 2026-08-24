--[[
	MonetizationService - developer product receipts.

	Idempotency is the whole game here. Roblox retries receipts until the handler returns
	PurchaseGranted, so the same PurchaseId can arrive many times, including after a
	server crash. The receipt is therefore recorded in a data store BEFORE the reward is
	handed over:

	  - receipt already recorded  -> return PurchaseGranted without granting again
	  - record succeeds           -> grant, return PurchaseGranted
	  - record fails              -> return NotProcessedYet so Roblox retries later

	A product with ProductId == 0 is not configured, so it grants nothing. That keeps a
	half-configured game from handing out free rewards.

	Nothing here trusts the client. The receipt comes from MarketplaceService, not from a
	remote event, and prices and reward amounts are read from server config.
]]

local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WAIT_TIMEOUT = 10

local function waitFor(container, name)
	if not container then
		return nil
	end
	return container:WaitForChild(name, WAIT_TIMEOUT)
end

local services = waitFor(ServerScriptService:WaitForChild("Ironhold", WAIT_TIMEOUT), "Services")
local EconomyService = require(waitFor(services, "EconomyService"))

local MonetizationService = {}

local config = nil
local receiptStore = nil

function MonetizationService.init(gameConfig)
	config = gameConfig
	local ok, err = pcall(function()
		receiptStore = DataStoreService:GetDataStore(config.Persistence.ReceiptStoreName)
	end)
	if not ok then
		warn("[Ironhold] MonetizationService: receipt store unavailable: " .. tostring(err))
	end
end

local function findProductByProductId(productId)
	for name, product in pairs(config.Products) do
		if product.ProductId == productId then
			return name, product
		end
	end
	return nil, nil
end

local function recordReceipt(purchaseId, data)
	if not receiptStore then
		return false
	end
	local ok = pcall(function()
		receiptStore:UpdateAsync("rcpt_" .. tostring(purchaseId), function(current)
			if current then
				return current
			end
			return data
		end)
	end)
	return ok
end

local function receiptAlreadyRecorded(purchaseId)
	if not receiptStore then
		-- Without a receipt store we cannot prove idempotency, so refuse rather than
		-- risk granting the same purchase twice.
		return nil
	end
	local ok, result = pcall(function()
		return receiptStore:GetAsync("rcpt_" .. tostring(purchaseId))
	end)
	if not ok then
		return nil
	end
	return result ~= nil
end

local function grant(player, productName, product)
	if product.Special == "RepairCore" then
		return true
	end
	if not product.Currency or not product.Amount or product.Amount <= 0 then
		warn("[Ironhold] Monetization: product " .. tostring(productName) .. " has no valid reward.")
		return false
	end
	EconomyService.earn(player, product.Currency, product.Amount)
	return true
end

function MonetizationService.setup()
	if not config.Flags.MonetizationEnabled then
		print("[Ironhold] Monetization disabled by config; ProcessReceipt not installed.")
		return
	end

	MarketplaceService.ProcessReceipt = function(receiptInfo)
		if type(receiptInfo) ~= "table" then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		local productName, product = findProductByProductId(receiptInfo.ProductId)
		if not product then
			warn(("[Ironhold] Receipt for unknown product id %s; not granting."):format(
				tostring(receiptInfo.ProductId)))
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		if product.ProductId == 0 then
			warn("[Ironhold] Product " .. tostring(productName) .. " is not configured (id 0); not granting.")
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
		if not player then
			-- Player left. Retry later so the purchase is not lost.
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		local already = receiptAlreadyRecorded(receiptInfo.PurchaseId)
		if already == nil then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		if already then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end

		local recorded = recordReceipt(receiptInfo.PurchaseId, {
			ProductId = receiptInfo.ProductId,
			PlayerId = receiptInfo.PlayerId,
			Unix = os.time(),
		})
		if not recorded then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		grant(player, productName, product)
		print(("[Ironhold] Granted %s to %s (purchase %s)."):format(
			productName, player.Name, tostring(receiptInfo.PurchaseId)))
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
end

return MonetizationService
