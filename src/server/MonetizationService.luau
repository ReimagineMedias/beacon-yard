--!strict

-- ProcessReceipt is the only place a developer product becomes coins.
-- The handler grants 50, writes the profile, then records the purchase id.
-- PurchaseGranted is returned only after both saves. The same id a second
-- time reads that record and does not grant again. Studio simulates the
-- prompt, so a test click does not spend Robux. The product id lives in
-- Ids.luau; at 0 the Coin Pack is off and the prompt is refused.

local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local serverFolder = script.Parent
if serverFolder == nil then
	error("MonetizationService is not parented")
end

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")

local function childModule(parent: Instance, name: string): ModuleScript
	local child = parent:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error(name .. " must be a ModuleScript")
	end
	return child
end

local Config = require(childModule(sharedFolder, "Config")) :: {
	COIN_PACK_COINS: number,
	DATASTORE_NAME: string,
}
local Ids = require(childModule(sharedFolder, "Ids")) :: {
	COIN_PACK_PRODUCT_ID: number,
}
local Remotes = require(childModule(serverFolder, "Remotes"))
local Analytics = require(childModule(serverFolder, "Analytics")) :: {
	log: (player: Player, eventName: string, value: number?) -> (),
	onboarding: (player: Player, step: "StartedDrill" | "SurvivedDrill" | "FirstPurchase") -> boolean,
	coinSource: (player: Player, amount: number, balance: number, transactionType: string, sku: string) -> (),
	coinSink: (player: Player, amount: number, balance: number, transactionType: string, sku: string) -> (),
}
local DataService = require(childModule(serverFolder, "DataService")) :: {
	addCoins: (player: Player, amount: number) -> number,
	save: (player: Player) -> boolean,
	store: () -> DataStore?,
}

type ReceiptRecord = {
	granted: boolean,
	userId: number,
	productId: number,
	coins: number,
	at: number,
}

local MonetizationService = {}

local started = false
local grantedIds: { [string]: boolean } = {}

local function receiptKey(purchaseId: string): string
	local cleaned = string.gsub(purchaseId, "[^%w%-]", "")
	local key = "r_" .. cleaned
	if #key > 50 then
		return string.sub(key, 1, 50)
	end
	return key
end

local function readReceipt(raw: unknown): { PurchaseId: string, PlayerId: number, ProductId: number }?
	if typeof(raw) ~= "table" then
		return nil
	end
	local record = raw :: { [string]: unknown }
	local purchaseId = record.PurchaseId
	local playerId = record.PlayerId
	local productId = record.ProductId
	if typeof(purchaseId) ~= "string" or purchaseId == "" then
		return nil
	end
	if typeof(playerId) ~= "number" or typeof(productId) ~= "number" then
		return nil
	end
	return {
		PurchaseId = purchaseId,
		PlayerId = playerId,
		ProductId = productId,
	}
end

local function alreadyGranted(dataStore: DataStore, purchaseId: string): boolean?
	if grantedIds[purchaseId] then
		return true
	end
	local ok, previous = pcall(function()
		return dataStore:GetAsync(receiptKey(purchaseId))
	end)
	if not ok then
		return nil
	end
	if typeof(previous) == "table" then
		local record = previous :: { granted: unknown }
		if record.granted == true then
			grantedIds[purchaseId] = true
			return true
		end
	end
	return false
end

function MonetizationService.process(raw: unknown): Enum.ProductPurchaseDecision
	local receipt = readReceipt(raw)
	if receipt == nil or Ids.COIN_PACK_PRODUCT_ID <= 0 or receipt.ProductId ~= Ids.COIN_PACK_PRODUCT_ID then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local dataStore = DataService.store()
	if dataStore == nil then
		local ok, fallback = pcall(function()
			return DataStoreService:GetDataStore(Config.DATASTORE_NAME)
		end)
		if not ok or fallback == nil then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		dataStore = fallback
	end
	if dataStore == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local prior = alreadyGranted(dataStore, receipt.PurchaseId)
	if prior == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if prior then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if player == nil or player.Parent == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	DataService.addCoins(player, Config.COIN_PACK_COINS)
	if not DataService.save(player) then
		DataService.addCoins(player, -Config.COIN_PACK_COINS)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local wrote = false
	local writeOk, stored = pcall(function()
		return dataStore:UpdateAsync(receiptKey(receipt.PurchaseId), function(previous: unknown): ReceiptRecord?
			if typeof(previous) == "table" and (previous :: { granted: unknown }).granted == true then
				return previous :: ReceiptRecord
			end
			wrote = true
			return {
				granted = true,
				userId = receipt.PlayerId,
				productId = receipt.ProductId,
				coins = Config.COIN_PACK_COINS,
				at = os.time(),
			}
		end)
	end)

	if not writeOk or typeof(stored) ~= "table" then
		DataService.addCoins(player, -Config.COIN_PACK_COINS)
		DataService.save(player)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local record = stored :: { granted: unknown }
	if record.granted ~= true then
		DataService.addCoins(player, -Config.COIN_PACK_COINS)
		DataService.save(player)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- Another server stored the receipt first. This server already added
	-- coins, so take them back and keep the recorded grant.
	if not wrote then
		DataService.addCoins(player, -Config.COIN_PACK_COINS)
		DataService.save(player)
	else
		local balance = DataService.addCoins(player, 0)
		Analytics.coinSource(
			player,
			Config.COIN_PACK_COINS,
			balance,
			Enum.AnalyticsEconomyTransactionType.IAP.Name,
			"CoinPack"
		)
		Analytics.onboarding(player, "FirstPurchase")
		Remotes.fireClient("Feedback", player, "buy", "Coin Pack")
	end

	grantedIds[receipt.PurchaseId] = true
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function MonetizationService.prompt(player: Player)
	if Ids.COIN_PACK_PRODUCT_ID <= 0 then
		Remotes.fireClient("Feedback", player, "deny", "Coin Pack is off: set COIN_PACK_PRODUCT_ID")
		return
	end
	MarketplaceService:PromptProductPurchase(player, Ids.COIN_PACK_PRODUCT_ID)
end

function MonetizationService.start()
	if started then
		return
	end
	started = true
	if Ids.COIN_PACK_PRODUCT_ID <= 0 then
		warn("[Ids] COIN_PACK_PRODUCT_ID is 0, so the Coin Pack is off. Set it in Ids.local.luau to sell it.")
	end
	MarketplaceService.ProcessReceipt = function(receiptInfo)
		return MonetizationService.process(receiptInfo)
	end
end

return MonetizationService
