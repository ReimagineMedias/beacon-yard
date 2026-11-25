--!strict

-- Starts from m14-ship.
-- Not part of the default suite. Capstone project 3: Cosmetic pass trail,
-- localized shop label and React shop touch target check.
-- Run it with RunGameTests:Invoke("capstone_cosmetic_trail", "capstone-cosmetic-trail") (see challenges/README.md); the
-- runner requires it in the server script's require cache.

local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

type ChallengeCtx = {
	player: Player?,
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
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

local function findTrail(character: Model): Trail?
	local found = character:FindFirstChild("PassTrail", true)
	if found ~= nil and found:IsA("Trail") then
		return found
	end
	return nil
end

local function run(ctx: ChallengeCtx?)
	local player = if ctx ~= nil and ctx.player ~= nil then ctx.player else Players:GetPlayers()[1]
	if player == nil then
		report(ctx, "trail_player", false, "no player in the server")
		return
	end

	local passModule = serverModule("PassService")
	local dataModule = serverModule("DataService")
	local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
	local labelsModule = if sharedFolder then sharedFolder:FindFirstChild("ShopLabels") else nil
	if passModule == nil or dataModule == nil or labelsModule == nil or not labelsModule:IsA("ModuleScript") then
		report(ctx, "trail_modules", false, "PassService, DataService or ShopLabels is missing")
		return
	end

	local PassService = require(passModule) :: {
		hasTrail: ((player: Player) -> boolean)?,
		setTrail: ((player: Player, owned: boolean) -> ())?,
	}
	local DataService = require(dataModule) :: {
		applySpeed: (player: Player) -> (),
	}
	local ShopLabels = require(labelsModule) :: {
		source: () -> { [string]: string },
	}

	local hasTrail = PassService.hasTrail
	local setTrail = PassService.setTrail
	if typeof(hasTrail) ~= "function" or typeof(setTrail) ~= "function" then
		report(
			ctx,
			"trail_api",
			false,
			"PassService.hasTrail(player) and PassService.setTrail(player, owned) are required"
		)
		return
	end

	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if character == nil or humanoid == nil then
		report(ctx, "trail_character", false, "player character or Humanoid is missing")
		return
	end

	local beforeOwned = hasTrail(player)
	DataService.applySpeed(player)
	local speedBefore = humanoid.WalkSpeed

	setTrail(player, true)
	DataService.applySpeed(player)
	local onTrail = findTrail(character)
	local onOk = hasTrail(player) == true
		and player:GetAttribute("TrailPass") == true
		and onTrail ~= nil
		and onTrail.Enabled == true
		and onTrail.Attachment0 ~= nil
		and onTrail.Attachment1 ~= nil
	report(
		ctx,
		"trail_enabled",
		onOk,
		string.format(
			"hasTrail=%s attr=%s trail=%s enabled=%s",
			tostring(hasTrail(player)),
			tostring(player:GetAttribute("TrailPass")),
			tostring(onTrail),
			if onTrail then tostring(onTrail.Enabled) else "nil"
		)
	)
	report(
		ctx,
		"trail_no_speed_bonus",
		humanoid.WalkSpeed == speedBefore,
		string.format("cosmetic trail changed WalkSpeed from %.1f to %.1f", speedBefore, humanoid.WalkSpeed)
	)

	setTrail(player, false)
	DataService.applySpeed(player)
	local offTrail = findTrail(character)
	local offOk = hasTrail(player) == false
		and player:GetAttribute("TrailPass") == false
		and (offTrail == nil or offTrail.Enabled == false)
		and humanoid.WalkSpeed == speedBefore
	report(
		ctx,
		"trail_disabled",
		offOk,
		string.format(
			"hasTrail=%s attr=%s trailEnabled=%s speed=%.1f",
			tostring(hasTrail(player)),
			tostring(player:GetAttribute("TrailPass")),
			if offTrail then tostring(offTrail.Enabled) else "removed",
			humanoid.WalkSpeed
		)
	)

	-- Restore pre-test state.
	setTrail(player, beforeOwned)

	-- Check localized label key in ShopLabels and BeaconStrings.
	local english = ShopLabels.source()["shop.trail"]
	report(
		ctx,
		"trail_label_source",
		typeof(english) == "string" and #english > 0,
		"ShopLabels.source()['shop.trail'] must be a non-empty English label"
	)

	local tableInst = LocalizationService:FindFirstChild("BeaconStrings")
	local localeOk = false
	if tableInst ~= nil and tableInst:IsA("LocalizationTable") then
		for _, entry in tableInst:GetEntries() do
			if entry.Key == "shop.trail" and typeof(entry.Values) == "table" then
				local en = entry.Values.en
				local fr = entry.Values.fr
				local es = entry.Values.es
				if
					typeof(en) == "string"
					and #en > 0
					and typeof(fr) == "string"
					and #fr > 0
					and typeof(es) == "string"
					and #es > 0
				then
					localeOk = true
					break
				end
			end
		end
	end
	report(
		ctx,
		"trail_locale_csv",
		localeOk,
		"src/locale/Strings.csv (BeaconStrings) must have a shop.trail row with en, fr and es text"
	)
end

return {
	name = "capstone-cosmetic-trail",
	milestone = "m14-ship",
	run = run,
}
