--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for a second developer product. Not part of the default suite.
-- The product id is workspace.TestSecondProductId. Do not create a real product.
-- Require this module from the server script's require cache.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: {
	DATASTORE_NAME: string,
}

local TEST_PRODUCT_ID = 424242
local SECOND_PACK_COINS = 20

type MonetizationApi = {
	process: (raw: unknown) -> Enum.ProductPurchaseDecision,
}

type Ctx = {
	player: Player?,
}

local function serverModule(name: string): ModuleScript
	local server = ServerScriptService:WaitForChild("Server")
	local child = server:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error(name .. " is not a ModuleScript")
	end
	return child
end

local MonetizationService = require(serverModule("MonetizationService")) :: MonetizationApi

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
end

local function expect(name: string, ok: boolean, reason: string)
	if ok then
		pass(name)
	else
		fail(name, reason)
	end
end

local function coinValue(player: Player): number
	local stats = player:FindFirstChild("leaderstats")
	local coins = stats and stats:FindFirstChild("Coins")
	if coins and coins:IsA("IntValue") then
		return coins.Value
	end
	return -1
end

local function receiptKey(purchaseId: string): string
	local cleaned = string.gsub(purchaseId, "[^%w%-]", "")
	local key = "r_" .. cleaned
	if #key > 50 then
		return string.sub(key, 1, 50)
	end
	return key
end

local function run(ctx: Ctx?)
	local player = if ctx and ctx.player then ctx.player else Players:GetPlayers()[1]
	if player == nil then
		fail("second_product", "no player in the server")
		print("TEST SUITE DONE")
		return
	end

	local storeOk, storeOrErr = pcall(function()
		return DataStoreService:GetDataStore(Config.DATASTORE_NAME)
	end)
	if not storeOk or storeOrErr == nil then
		fail("second_product", "store unavailable: " .. tostring(storeOrErr))
		print("TEST SUITE DONE")
		return
	end
	local dataStore = storeOrErr :: DataStore

	local function finish()
		workspace:SetAttribute("TestSecondProductId", nil)
	end

	workspace:SetAttribute("TestSecondProductId", TEST_PRODUCT_ID)
	local purchaseId = "t" .. string.gsub(HttpService:GenerateGUID(false), "-", "")
	local receipt = {
		PurchaseId = purchaseId,
		PlayerId = player.UserId,
		ProductId = TEST_PRODUCT_ID,
	}
	local before = coinValue(player)
	local first = MonetizationService.process(receipt)
	local mid = coinValue(player)
	local second = MonetizationService.process(receipt)
	local after = coinValue(player)
	local granted = Enum.ProductPurchaseDecision.PurchaseGranted
	expect(
		"second_product_once",
		first == granted and second == granted and mid == before + SECOND_PACK_COINS and after == mid,
		string.format(
			"first=%s second=%s coins %d -> %d -> %d product=%d",
			tostring(first),
			tostring(second),
			before,
			mid,
			after,
			TEST_PRODUCT_ID
		)
	)

	local key = receiptKey(purchaseId)
	local readOk, raw = pcall(function()
		return dataStore:GetAsync(key)
	end)
	local record = if readOk and typeof(raw) == "table" then raw :: { [string]: unknown } else nil
	expect(
		"second_product_record",
		record ~= nil
			and record.granted == true
			and record.coins == SECOND_PACK_COINS
			and record.productId == TEST_PRODUCT_ID,
		string.format("key=%s raw=%s", key, if record then HttpService:JSONEncode(record) else tostring(raw))
	)

	finish()
	print("TEST SUITE DONE")
end

return {
	name = "monetization",
	milestone = "m06-drone-wrench",
	run = run,
}
