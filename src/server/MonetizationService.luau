--!strict

-- ProcessReceipt is the only place a developer product becomes coins.
-- Roblox's safe order keeps the purchase id in the same saved record as
-- the coins: check the id is not in the player's data, add the 50 coins
-- and write the id into that same data (ReceiptRules.applyReceipt), save
-- that one record and wait, and return PurchaseGranted only when the
-- save landed. The same write adds the coins to boughtCoins, the part of
-- the balance a Rebuild never destroys (CoinSplit). A server that stops at any point leaves both facts saved
-- or neither, so a receipt Roblox delivers again never pays twice. Studio
-- simulates the prompt, so a test click does not spend Robux. The product
-- id lives in Ids.luau; at 0 the Coin Pack is off and the prompt is
-- refused.
--
-- m12 to m13 recorded each purchase in a separate DataStore row,
-- r_<purchaseId>, after the profile save. That is two writes with a gap
-- between them. Nothing writes those rows any more. They are still read
-- once for a purchase that is not in the profile, because a receipt that
-- an older server recorded there but did not finish returning can still
-- be delivered again, for example while old and new servers run side by
-- side during an update.

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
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
}
local Ids = require(childModule(sharedFolder, "Ids")) :: {
	COIN_PACK_PRODUCT_ID: number,
}
local Remotes = require(script.Parent.Remotes)
local Analytics = require(childModule(serverFolder, "Analytics")) :: {
	log: (player: Player, eventName: string, value: number?) -> (),
	onboarding: (player: Player, step: "StartedDrill" | "SurvivedDrill" | "FirstPurchase") -> boolean,
	coinSource: (player: Player, amount: number, balance: number, transactionType: string, sku: string) -> (),
	coinSink: (player: Player, amount: number, balance: number, transactionType: string, sku: string) -> (),
}
local ReceiptRules = require(script.Parent.ReceiptRules)
local DataService = require(childModule(serverFolder, "DataService")) :: {
	tryGet: (player: Player) -> GrantData?,
	syncCoins: (player: Player) -> (),
	save: (player: Player) -> boolean,
	store: () -> DataStore?,
}

-- The profile fields this module touches: the receipt fields plus
-- boughtCoins, which grows with each Coin Pack.
type GrantData = {
	coins: number,
	recentPurchaseIds: { string },
	boughtCoins: number,
}

local MonetizationService = {}
MonetizationService.deps = { "Analytics", "DataService", "Remotes" }

local started = false
-- Purchase ids a handler is working on right now. A second delivery of the
-- same id while the save is still waiting must not read the unsaved id in
-- memory as a finished grant.
local inFlight: { [string]: boolean } = {}

-- The key of the row older servers wrote (see the header).
local function legacyReceiptKey(purchaseId: string): string
	local cleaned = string.gsub(purchaseId, "[^%w%-]", "")
	local key = "r_" .. cleaned
	if #key > 50 then
		return string.sub(key, 1, 50)
	end
	return key
end

local function readReceipt(raw: unknown): ReceiptRules.ReceiptInfo?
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

-- True or false from the old r_ row, nil when it could not be read.
local function legacyGranted(dataStore: DataStore, purchaseId: string): boolean?
	local ok, previous = pcall(function()
		return dataStore:GetAsync(legacyReceiptKey(purchaseId))
	end)
	if not ok then
		return nil
	end
	if typeof(previous) == "table" then
		return (previous :: { granted: unknown }).granted == true
	end
	return false
end

local function grantReceipt(receipt: ReceiptRules.ReceiptInfo): Enum.ProductPurchaseDecision
	local granted = Enum.ProductPurchaseDecision.PurchaseGranted
	local notYet = Enum.ProductPurchaseDecision.NotProcessedYet

	-- The player must be in this server: their profile is locked to it.
	-- Roblox delivers the receipt again when they next join.
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if player == nil or player.Parent == nil then
		return notYet
	end
	local data = DataService.tryGet(player)
	if data == nil then
		return notYet
	end

	-- Anything in the profile was saved with its coins (a failed save is
	-- undone below), so it is a finished grant.
	if ReceiptRules.hasPurchase(data, receipt.PurchaseId) then
		return granted
	end

	local dataStore = DataService.store()
	if dataStore == nil then
		-- No DataStore access: the save below could not land either.
		return notYet
	end
	local legacy = legacyGranted(dataStore, receipt.PurchaseId)
	if legacy == nil then
		return notYet
	end
	if legacy then
		return granted
	end

	local applied = ReceiptRules.applyReceipt(data, receipt, Config.COIN_PACK_COINS)
	if applied == nil then
		-- The id appeared in the profile while the old row was being read.
		return granted
	end
	data.boughtCoins += Config.COIN_PACK_COINS
	DataService.syncCoins(player)

	if not DataService.save(player) then
		ReceiptRules.undoReceipt(data, receipt, Config.COIN_PACK_COINS, applied)
		data.boughtCoins = math.max(0, data.boughtCoins - Config.COIN_PACK_COINS)
		DataService.syncCoins(player)
		return notYet
	end

	Analytics.coinSource(
		player,
		Config.COIN_PACK_COINS,
		data.coins,
		Enum.AnalyticsEconomyTransactionType.IAP.Name,
		"CoinPack"
	)
	Analytics.onboarding(player, "FirstPurchase")
	Remotes.fireClient("Feedback", player, "buy", "Coin Pack")
	return granted
end

function MonetizationService.process(raw: unknown): Enum.ProductPurchaseDecision
	local receipt = readReceipt(raw)
	if receipt == nil or Ids.COIN_PACK_PRODUCT_ID <= 0 or receipt.ProductId ~= Ids.COIN_PACK_PRODUCT_ID then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if inFlight[receipt.PurchaseId] then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	inFlight[receipt.PurchaseId] = true
	local ok, decision = pcall(grantReceipt, receipt)
	inFlight[receipt.PurchaseId] = nil
	if not ok then
		warn("[Monetization] receipt " .. receipt.PurchaseId .. " failed: " .. tostring(decision))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return decision :: Enum.ProductPurchaseDecision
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
