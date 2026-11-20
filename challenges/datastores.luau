--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for a daily reward. Not part of the default suite.
-- Two days are workspace.TestDailyDay, not the wall clock.
-- Require this module from the server script's require cache.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: {
	DATASTORE_NAME: string,
}

local DAILY_COINS = 15

type Profile = {
	coins: number,
	speedOwned: boolean,
	lastDailyDay: number?,
}

type DataApi = {
	save: (player: Player) -> boolean,
	get: (player: Player) -> Profile,
	claimUser: (userId: number) -> (Profile, boolean),
	claimDaily: ((player: Player) -> (boolean, number))?,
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

local DataService = require(serverModule("DataService")) :: DataApi

local function coinValue(player: Player): number
	local stats = player:FindFirstChild("leaderstats")
	local coins = stats and stats:FindFirstChild("Coins")
	if coins and coins:IsA("IntValue") then
		return coins.Value
	end
	return -1
end

local function readRow(dataStore: DataStore, userId: number): { [string]: unknown }?
	local ok, raw = pcall(function()
		return dataStore:GetAsync(tostring(userId))
	end)
	if ok and typeof(raw) == "table" then
		return raw :: { [string]: unknown }
	end
	return nil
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
		expect("daily_reward", false, "no player in the server")
		print("TEST SUITE DONE")
		return
	end

	local claimDaily = DataService.claimDaily
	if claimDaily == nil then
		expect("daily_reward_api", false, "DataService.claimDaily is missing")
		print("TEST SUITE DONE")
		return
	end

	local storeOk, storeOrErr = pcall(function()
		return DataStoreService:GetDataStore(Config.DATASTORE_NAME)
	end)
	if not storeOk or storeOrErr == nil then
		expect("daily_reward", false, "store unavailable: " .. tostring(storeOrErr))
		print("TEST SUITE DONE")
		return
	end
	local dataStore = storeOrErr :: DataStore

	local function finish()
		workspace:SetAttribute("TestDailyDay", nil)
	end

	workspace:SetAttribute("TestDailyDay", 2000)
	local before = coinValue(player)
	local grantedFirst, totalFirst = claimDaily(player)
	local afterFirst = coinValue(player)
	expect(
		"daily_first_day",
		grantedFirst == true and afterFirst == before + DAILY_COINS and totalFirst == afterFirst,
		string.format(
			"granted=%s coins %d -> %d total=%s",
			tostring(grantedFirst),
			before,
			afterFirst,
			tostring(totalFirst)
		)
	)

	local grantedSame = claimDaily(player)
	local afterSame = coinValue(player)
	expect(
		"daily_same_day",
		grantedSame == false and afterSame == afterFirst,
		string.format("granted=%s coins %d -> %d", tostring(grantedSame), afterFirst, afterSame)
	)

	workspace:SetAttribute("TestDailyDay", 2001)
	local grantedNext, totalNext = claimDaily(player)
	local afterNext = coinValue(player)
	local row = readRow(dataStore, player.UserId)
	expect(
		"daily_next_day",
		grantedNext == true
			and afterNext == afterSame + DAILY_COINS
			and totalNext == afterNext
			and row ~= nil
			and row.lastDailyDay == 2001
			and row.coins == afterNext,
		string.format(
			"granted=%s coins %d -> %d lastDailyDay=%s storedCoins=%s",
			tostring(grantedNext),
			afterSame,
			afterNext,
			tostring(if row then row.lastDailyDay else nil),
			tostring(if row then row.coins else nil)
		)
	)

	local loaded = DataService.claimUser(player.UserId)
	local afterClaim = readRow(dataStore, player.UserId)
	expect(
		"daily_survives_claim",
		loaded.lastDailyDay == 2001
			and loaded.coins == afterNext
			and afterClaim ~= nil
			and afterClaim.lastDailyDay == 2001,
		string.format(
			"loadedDay=%s loadedCoins=%s storedDay=%s",
			tostring(loaded.lastDailyDay),
			tostring(loaded.coins),
			tostring(if afterClaim then afterClaim.lastDailyDay else nil)
		)
	)

	finish()
	print("TEST SUITE DONE")
end

return {
	name = "datastores",
	milestone = "m06-drone-wrench",
	run = run,
}
