--!strict

-- Starts from m14-ship.
-- Level 3 check for a second developer product. Not part of the default suite.
-- The product id is the TestSecondProductId attribute on workspace (workspace:GetAttribute("TestSecondProductId")). Do not create a real product.
-- Run it with RunGameTests:Invoke("monetization", "monetization-second-product") (see challenges/README.md); the
-- Course Runner requires it from the server script's require cache.
-- A receipt's purchase id is saved inside the player's profile with the
-- coins (recentPurchaseIds), so the record check reads the profile.

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local ServerScriptService = game:GetService("ServerScriptService")

local TEST_PRODUCT_ID = 424242
local SECOND_PACK_COINS = 20

type MonetizationApi = {
	process: (raw: unknown) -> Enum.ProductPurchaseDecision,
}

type ProfileApi = {
	get: (player: Player) -> { coins: number, recentPurchaseIds: { string } },
	readSaved: (userId: number) -> { coins: number, recentPurchaseIds: { string } }?,
}

type Ctx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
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
local DataService = require(serverModule("DataService")) :: ProfileApi

local function coinValue(player: Player): number
	local stats = player:FindFirstChild("leaderstats")
	local coins = stats and stats:FindFirstChild("Coins")
	if coins and coins:IsA("IntValue") then
		return coins.Value
	end
	return -1
end

local function run(ctx: Ctx?)
	local function expect(name: string, ok: boolean, reason: string)
		if type(ctx) == "table" and ctx.expect then
			ctx.expect(name, ok, reason)
		elseif ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end

	local player = if ctx and ctx.player then ctx.player else Players:GetPlayers()[1]
	if player == nil then
		expect("second_product", false, "no player in the server")
		print("TEST SUITE DONE")
		return
	end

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

	-- The id is in the profile exactly once, next to the coins it paid for.
	-- readSaved needs DataStore access, the same as the save that
	-- process waits for.
	local profile = DataService.get(player)
	local inProfile = 0
	for _, id in profile.recentPurchaseIds do
		if id == purchaseId then
			inProfile += 1
		end
	end
	local saved = DataService.readSaved(player.UserId)
	local savedCount = 0
	if saved ~= nil then
		for _, id in saved.recentPurchaseIds do
			if id == purchaseId then
				savedCount += 1
			end
		end
	end
	expect(
		"second_product_record",
		inProfile == 1 and saved ~= nil and savedCount == 1 and saved.coins == profile.coins,
		string.format(
			"in profile=%d saved=%s",
			inProfile,
			if saved then HttpService:JSONEncode({ count = savedCount, coins = saved.coins }) else "nil"
		)
	)

	finish()
	print("TEST SUITE DONE")
end

return {
	name = "monetization",
	milestone = "m14-ship",
	run = run,
}
