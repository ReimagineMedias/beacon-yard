--!strict

-- Starts from m14-ship.
-- Not part of the default suite. Capstone project 7: Ship-ready staging check.
-- Run on your privately published m14-ship staging place (with Studio Access
-- to API Services enabled) with RunGameTests:Invoke("capstone_ship", "capstone-ship").

local LocalizationService = game:GetService("LocalizationService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local EXPECTED_REMOTES = { "RoundState", "Feedback", "ShopOpen", "ShopBuy", "Swing", "SetSetting" }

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

local function run(ctx: ChallengeCtx?)
	local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
	local idsModule = if sharedFolder then sharedFolder:FindFirstChild("Ids") else nil
	local configModule = if sharedFolder then sharedFolder:FindFirstChild("Config") else nil
	local flagModule = serverModule("FlagService")
	local dataModule = serverModule("DataService")
	if
		idsModule == nil
		or not idsModule:IsA("ModuleScript")
		or configModule == nil
		or not configModule:IsA("ModuleScript")
		or flagModule == nil
		or dataModule == nil
	then
		report(ctx, "ship_modules", false, "Shared.Ids, Shared.Config, FlagService or DataService is missing")
		return
	end

	local Ids = require(idsModule) :: {
		UNIVERSE_ID: number,
		PLACE_ID: number,
		YARD_PLACE_ID: number,
	}
	local Config = require(configModule) :: {
		COIN_VALUE: number,
		ROUND_SECONDS: number,
		WRENCH_DAMAGE: number,
		EVENT_MAX_MULTIPLIER: number,
	}
	local FlagService = require(flagModule) :: {
		multiplier: (enabled: unknown, value: unknown) -> number,
	}
	local DataService = require(dataModule) :: {
		store: () -> DataStore?,
	}

	report(
		ctx,
		"ship_ids_set",
		Ids.UNIVERSE_ID > 0 and Ids.PLACE_ID > 0,
		string.format(
			"set UNIVERSE_ID (%d) and PLACE_ID (%d) in git-ignored src/shared/Ids.local.luau",
			Ids.UNIVERSE_ID,
			Ids.PLACE_ID
		)
	)

	-- In a published place the ids must be the ones this place runs as:
	-- game.GameId is the universe id and game.PlaceId the place id. An
	-- unpublished place has both at 0, so there is nothing to compare yet.
	-- The second place (YARD_PLACE_ID) counts too, when it is set.
	if game.GameId == 0 or game.PlaceId == 0 then
		print(
			"TEST SKIP ship_ids_match: this place is not published (GameId and PlaceId are 0), so the ids cannot be compared"
		)
	else
		local placeOk = game.PlaceId == Ids.PLACE_ID or (Ids.YARD_PLACE_ID > 0 and game.PlaceId == Ids.YARD_PLACE_ID)
		report(
			ctx,
			"ship_ids_match",
			game.GameId == Ids.UNIVERSE_ID and placeOk,
			string.format(
				"Ids.local.luau has UNIVERSE_ID %d, PLACE_ID %d, YARD_PLACE_ID %d, but this place runs as GameId %d, PlaceId %d",
				Ids.UNIVERSE_ID,
				Ids.PLACE_ID,
				Ids.YARD_PLACE_ID,
				game.GameId,
				game.PlaceId
			)
		)
	end

	report(
		ctx,
		"ship_streaming_enabled",
		workspace.StreamingEnabled == true,
		"Workspace.StreamingEnabled must stay true at m14-ship"
	)

	local strings = LocalizationService:FindFirstChild("BeaconStrings")
	report(
		ctx,
		"ship_localization_table",
		strings ~= nil and strings:IsA("LocalizationTable"),
		"LocalizationService.BeaconStrings is missing"
	)

	local remoteFolder = ReplicatedStorage:FindFirstChild("Remotes")
	local missing: { string } = {}
	for _, remoteName in EXPECTED_REMOTES do
		local remote = if remoteFolder then remoteFolder:FindFirstChild(remoteName) else nil
		if remote == nil or not remote:IsA("RemoteEvent") then
			table.insert(missing, remoteName)
		end
	end
	report(ctx, "ship_remotes_six", #missing == 0, "missing RemoteEvents: " .. table.concat(missing, ", "))

	report(
		ctx,
		"ship_config_contract",
		Config.COIN_VALUE == 5
			and Config.ROUND_SECONDS == 40
			and Config.WRENCH_DAMAGE == 34
			and Config.EVENT_MAX_MULTIPLIER == 5,
		"core Config.luau numbers drifted from the m14-ship contract"
	)

	local flagOff = FlagService.multiplier(false, 3)
	local flagClamped = FlagService.multiplier(true, 99)
	report(
		ctx,
		"ship_flag_clamp",
		flagOff == 1 and flagClamped == Config.EVENT_MAX_MULTIPLIER,
		string.format("FlagService.multiplier gave off=%s clamped=%s", tostring(flagOff), tostring(flagClamped))
	)

	report(
		ctx,
		"ship_api_access",
		DataService.store() ~= nil,
		"DataStores are unavailable; publish the place privately and enable Studio Access to API Services"
	)
end

return {
	name = "capstone-ship",
	milestone = "m14-ship",
	run = run,
}
