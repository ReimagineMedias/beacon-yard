--!strict

-- Starts from m14-ship.
-- Not part of the default suite. Capstone project 2: ProfileStore daily grant.
-- Run it with RunGameTests:Invoke("capstone_daily_profile", "capstone-daily-profile") (see challenges/README.md); the
-- runner requires it in the server script's require cache.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

type ChallengeCtx = {
	player: Player?,
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

type MockProfile = {
	Data: { [string]: unknown },
	Reconcile: (self: MockProfile) -> (),
	EndSession: (self: MockProfile) -> (),
}

type MockStore = {
	StartSessionAsync: (self: MockStore, key: string) -> MockProfile?,
	RemoveAsync: (self: MockStore, key: string) -> boolean,
}

local function report(ctx: ChallengeCtx?, name: string, ok: boolean, reason: string)
	if ctx ~= nil and ctx.expect ~= nil then
		ctx.expect(name, ok, reason)
		return
	end
	if ok then
		print("TEST PASS " .. name)
	else
		print("TEST FAIL " .. name .. ": " .. reason)
	end
end

local function serverModule(name: string): ModuleScript?
	local server = ServerScriptService:FindFirstChild("Server")
	local child = if server then server:FindFirstChild(name) else nil
	if child ~= nil and child:IsA("ModuleScript") then
		return child
	end
	return nil
end

local function leaderstatsCoins(player: Player): number
	local stats = player:FindFirstChild("leaderstats")
	local coins = if stats then stats:FindFirstChild("Coins") else nil
	if coins ~= nil and coins:IsA("IntValue") then
		return coins.Value
	end
	return -1
end

local function run(ctx: ChallengeCtx?)
	local player = if ctx ~= nil and ctx.player ~= nil then ctx.player else Players:GetPlayers()[1]
	if player == nil then
		report(ctx, "daily_player", false, "no player in the server")
		return
	end

	local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
	local configModule = if sharedFolder then sharedFolder:FindFirstChild("Config") else nil
	local migrationModule = serverModule("DataMigration")
	local dataModule = serverModule("DataService")
	if configModule == nil or not configModule:IsA("ModuleScript") or migrationModule == nil or dataModule == nil then
		report(ctx, "daily_modules", false, "Config, DataMigration or DataService is missing")
		return
	end

	local Config = require(configModule) :: { [string]: unknown }
	local DataMigration = require(migrationModule) :: { template: () -> { [string]: unknown } }
	local DataService = require(dataModule) :: {
		get: (player: Player) -> { [string]: unknown },
		addCoins: (player: Player, amount: number) -> number,
		profileStore: () -> { Mock: MockStore },
		claimDaily: ((player: Player, now: number?) -> number)?,
	}

	local dailyCoins = Config.DAILY_COINS
	local dailyInterval = Config.DAILY_INTERVAL_SECONDS
	local configOk = typeof(dailyCoins) == "number"
		and dailyCoins > 0
		and dailyCoins % 1 == 0
		and typeof(dailyInterval) == "number"
		and dailyInterval > 0
	report(
		ctx,
		"daily_config",
		configOk,
		string.format(
			"need positive whole Config.DAILY_COINS (%s) and positive Config.DAILY_INTERVAL_SECONDS (%s)",
			tostring(dailyCoins),
			tostring(dailyInterval)
		)
	)
	if not configOk or typeof(dailyCoins) ~= "number" or typeof(dailyInterval) ~= "number" then
		return
	end

	local template = DataMigration.template()
	local templateOk = template.lastDaily == 0
	report(
		ctx,
		"daily_template",
		templateOk,
		"DataMigration.template().lastDaily must be 0, got " .. tostring(template.lastDaily)
	)

	-- Verify ProfileStore Reconcile fills lastDaily = 0 on an existing profile.
	local mock = DataService.profileStore().Mock
	local key = "CapstoneDaily_" .. string.gsub(HttpService:GenerateGUID(false), "-", "")
	local mockProfile = mock:StartSessionAsync(key)
	if mockProfile == nil then
		report(ctx, "daily_reconcile", false, "Mock:StartSessionAsync returned nil")
	else
		local reconciled: unknown = nil
		local reconcileOk, reconcileErr = pcall(function()
			mockProfile.Data.lastDaily = nil
			mockProfile:Reconcile()
			reconciled = mockProfile.Data.lastDaily
		end)
		-- Always end the session and remove the test key, even on an error.
		mockProfile:EndSession()
		mock:RemoveAsync(key)
		report(
			ctx,
			"daily_reconcile",
			reconcileOk and reconciled == 0,
			if reconcileOk
				then "after Reconcile(), lastDaily must be 0, got " .. tostring(reconciled)
				else "Reconcile errored: " .. tostring(reconcileErr)
		)
	end

	local claimDaily = DataService.claimDaily
	if typeof(claimDaily) ~= "function" then
		report(ctx, "daily_api", false, "DataService.claimDaily(player, now) is missing")
		return
	end

	local data = DataService.get(player)
	local savedCoins = if typeof(data.coins) == "number" then data.coins else 0
	local savedLastDaily = data.lastDaily

	local ok, err = pcall(function()
		data.lastDaily = 0
		local t0 = 1000
		local first = claimDaily(player, t0)
		local afterFirstCoins = if typeof(data.coins) == "number" then data.coins else -1
		local firstOk = first == dailyCoins
			and afterFirstCoins == savedCoins + dailyCoins
			and leaderstatsCoins(player) == afterFirstCoins
			and data.lastDaily == t0
		report(
			ctx,
			"daily_first_claim",
			firstOk,
			string.format(
				"paid=%s coins=%d leaderstats=%d lastDaily=%s",
				tostring(first),
				afterFirstCoins,
				leaderstatsCoins(player),
				tostring(data.lastDaily)
			)
		)

		local midTime = t0 + math.max(1, math.floor(dailyInterval / 2))
		local second = claimDaily(player, midTime)
		local afterSecondCoins = if typeof(data.coins) == "number" then data.coins else -1
		report(
			ctx,
			"daily_cooldown_blocks",
			second == 0 and afterSecondCoins == afterFirstCoins and data.lastDaily == t0,
			string.format(
				"second claim inside interval paid=%s coins=%d lastDaily=%s",
				tostring(second),
				afterSecondCoins,
				tostring(data.lastDaily)
			)
		)

		local nextTime = t0 + dailyInterval
		local third = claimDaily(player, nextTime)
		local afterThirdCoins = if typeof(data.coins) == "number" then data.coins else -1
		report(
			ctx,
			"daily_next_day_pays",
			third == dailyCoins
				and afterThirdCoins == savedCoins + dailyCoins * 2
				and leaderstatsCoins(player) == afterThirdCoins
				and data.lastDaily == nextTime,
			string.format(
				"third claim after interval paid=%s coins=%d lastDaily=%s",
				tostring(third),
				afterThirdCoins,
				tostring(data.lastDaily)
			)
		)
	end)

	-- Restore the player's pre-test state, whether the checks finished or
	-- claimDaily threw halfway.
	data.lastDaily = savedLastDaily
	local currentCoins = if typeof(data.coins) == "number" then data.coins else savedCoins
	if currentCoins ~= savedCoins then
		DataService.addCoins(player, savedCoins - currentCoins)
	end
	if not ok then
		report(ctx, "daily_claim_error", false, "claimDaily errored: " .. tostring(err))
	end
end

return {
	name = "capstone-daily-profile",
	milestone = "m14-ship",
	run = run,
}
