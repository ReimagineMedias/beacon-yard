--!strict

-- Starts from m14-ship.
-- Level 3 check for a daily reward. Not part of the default suite.
-- Two days are workspace.TestDailyDay, not the wall clock.
-- Run via ServerScriptService.RunGameTests:Invoke("datastores", "datastores-daily")
-- in a published place with Studio Access to API Services enabled.

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local DAILY_COINS = 15

type ProfileData = {
	coins: number,
	speedOwned: boolean,
	lastDailyDay: number?,
}

type DataApi = {
	get: (player: Player) -> ProfileData,
	save: (player: Player) -> boolean,
	readSaved: (userId: number) -> ProfileData?,
	store: () -> DataStore?,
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
		return
	end

	local claimDaily = DataService.claimDaily
	if claimDaily == nil then
		expect("daily_reward_api", false, "DataService.claimDaily is missing")
		return
	end

	if DataService.store() == nil then
		expect(
			"daily_reward",
			false,
			"DataStore unavailable: publish the place and enable Studio Access to API Services"
		)
		return
	end

	local function finish()
		workspace:SetAttribute("TestDailyDay", nil)
	end

	local profile = DataService.get(player)
	profile.lastDailyDay = nil

	workspace:SetAttribute("TestDailyDay", 2000)
	local before = coinValue(player)
	local grantedFirst, totalFirst = claimDaily(player)
	local afterFirst = coinValue(player)
	expect(
		"daily_first_day",
		grantedFirst == true
			and afterFirst == before + DAILY_COINS
			and totalFirst == afterFirst
			and profile.lastDailyDay == 2000,
		string.format(
			"granted=%s coins %d -> %d total=%s lastDailyDay=%s",
			tostring(grantedFirst),
			before,
			afterFirst,
			tostring(totalFirst),
			tostring(profile.lastDailyDay)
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
	expect(
		"daily_next_day",
		grantedNext == true
			and afterNext == afterSame + DAILY_COINS
			and totalNext == afterNext
			and profile.lastDailyDay == 2001,
		string.format(
			"granted=%s coins %d -> %d total=%s lastDailyDay=%s",
			tostring(grantedNext),
			afterSame,
			afterNext,
			tostring(totalNext),
			tostring(profile.lastDailyDay)
		)
	)

	local saved = DataService.readSaved(player.UserId)
	expect(
		"daily_saved_record",
		saved ~= nil and saved.lastDailyDay == 2001 and saved.coins == afterNext,
		string.format(
			"storedDay=%s storedCoins=%s expectedCoins=%d",
			tostring(if saved then saved.lastDailyDay else nil),
			tostring(if saved then saved.coins else nil),
			afterNext
		)
	)

	finish()
end

return {
	name = "datastores",
	milestone = "m14-ship",
	run = run,
}
