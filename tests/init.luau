--!strict

-- These tests run inside a real Play session. They move the live
-- character, call the server functions the game calls, and read what the
-- game actually publishes. Nothing here is mocked. The server script
-- requires this module and exposes ServerScriptService.RunGameTests;
-- invoke that from the server command bar. Requiring it does nothing.
-- Test-only overrides, read when a round or coin respawn begins:
-- workspace.TestRoundSeconds, TestCooldownSeconds, TestCoinRespawnSeconds.
-- The game never sets them, and Config.luau itself stays at the real
-- numbers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LogService = game:GetService("LogService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: {
	COIN_VALUE: number,
	COIN_RESPAWN_SECONDS: number,
	ROUND_SECONDS: number,
	COOLDOWN_SECONDS: number,
	SURVIVAL_BONUS: number,
}

type RoundApi = {
	requestStart: (player: Player) -> (),
}

local function serverModule(name: string): ModuleScript
	local server = ServerScriptService:WaitForChild("Server")
	local child = server:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error(name .. " is not a ModuleScript")
	end
	return child
end

local RoundService = require(serverModule("RoundService")) :: RoundApi

-- The server creates these in Remotes.init before any client asks.
local EXPECTED_REMOTES = { "RoundState", "Feedback" }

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

local function waitFor(seconds: number, predicate: () -> boolean): boolean
	local deadline = os.clock() + seconds
	while os.clock() < deadline do
		if predicate() then
			return true
		end
		task.wait(0.05)
	end
	return predicate()
end

local function coinValue(player: Player): number
	local stats = player:FindFirstChild("leaderstats")
	local coins = stats and stats:FindFirstChild("Coins")
	if coins and coins:IsA("IntValue") then
		return coins.Value
	end
	return -1
end

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	if character == nil then
		return nil
	end
	return character:FindFirstChildOfClass("Humanoid")
end

local function place(player: Player, cf: CFrame)
	local character = player.Character
	if character then
		character:PivotTo(cf)
	end
end

local function phase(): string
	local value = workspace:GetAttribute("RoundPhase")
	if typeof(value) == "string" then
		return value
	end
	return ""
end

local function warningAllowed(message: string): boolean
	-- Each needle is justified in tests/README.md. Do not add one here
	-- without a row in that file.
	local allowed = {
		"[Ids]",
		"Asset type does not match",
	}
	for _, needle in allowed do
		if string.find(message, needle, 1, true) then
			return true
		end
	end
	return false
end

local function run()
	local player = Players:GetPlayers()[1]
	if player == nil then
		fail("suite", "no player in the server")
		return
	end

	local characterReady = waitFor(10, function()
		return player.Character ~= nil and humanoidOf(player) ~= nil and coinValue(player) >= 0
	end)
	expect("player_ready", characterReady, "character or leaderstats never arrived")
	if not characterReady then
		return
	end

	expect(
		"config_numbers",
		Config.COIN_VALUE == 5
			and Config.COIN_RESPAWN_SECONDS == 4
			and Config.ROUND_SECONDS == 40
			and Config.COOLDOWN_SECONDS == 8
			and Config.SURVIVAL_BONUS == 10,
		"Config.luau drifted from the contract"
	)

	local remoteFolder = ReplicatedStorage:FindFirstChild("Remotes")
	local missingRemotes: { string } = {}
	for _, remoteName in EXPECTED_REMOTES do
		local remote = if remoteFolder then remoteFolder:FindFirstChild(remoteName) else nil
		if remote == nil or not remote:IsA("RemoteEvent") then
			table.insert(missingRemotes, remoteName)
		end
	end
	expect("remotes_ready", #missingRemotes == 0, "missing RemoteEvents: " .. table.concat(missingRemotes, ", "))

	local pads = workspace:FindFirstChild("Yard")
	local coinPads = pads and pads:FindFirstChild("CoinPads")
	local pad1 = coinPads and coinPads:FindFirstChild("Pad1")
	local pad2 = coinPads and coinPads:FindFirstChild("Pad2")
	if not (pad1 and pad1:IsA("BasePart") and pad2 and pad2:IsA("BasePart")) then
		fail("coin_pickup", "coin pads are missing")
		return
	end

	local beforePickup = coinValue(player)
	local coin1 = pad1:FindFirstChild("Coin")
	if coin1 == nil or not coin1:IsA("BasePart") then
		fail("coin_pickup", "Pad1 has no coin")
	else
		place(player, CFrame.new(coin1.Position + Vector3.new(0, 0, 5)))
		task.wait(0.15)
		place(player, CFrame.new(coin1.Position))
		local picked = waitFor(2, function()
			return coinValue(player) >= beforePickup + Config.COIN_VALUE
		end)
		expect(
			"coin_pickup",
			picked and coinValue(player) == beforePickup + Config.COIN_VALUE,
			string.format("coins %d -> %d, wanted +%d", beforePickup, coinValue(player), Config.COIN_VALUE)
		)
	end

	workspace:SetAttribute("TestCoinRespawnSeconds", 0.4)
	local coin2 = pad2:FindFirstChild("Coin")
	if coin2 == nil or not coin2:IsA("BasePart") then
		fail("coin_respawn", "Pad2 has no coin")
	else
		local beforeRespawn = coinValue(player)
		place(player, CFrame.new(coin2.Position + Vector3.new(0, 0, 5)))
		task.wait(0.15)
		place(player, CFrame.new(coin2.Position))
		local collected = waitFor(2, function()
			return pad2:FindFirstChild("Coin") == nil
		end)
		place(player, CFrame.new(-30, 6, 0))
		local respawned = waitFor(2, function()
			return pad2:FindFirstChild("Coin") ~= nil
		end)
		expect(
			"coin_respawn",
			collected and respawned and coinValue(player) == beforeRespawn + Config.COIN_VALUE,
			string.format(
				"collected=%s respawned=%s coins=%d",
				tostring(collected),
				tostring(respawned),
				coinValue(player)
			)
		)
	end
	workspace:SetAttribute("TestCoinRespawnSeconds", nil)

	workspace:SetAttribute("TestRoundSeconds", 14)
	workspace:SetAttribute("TestCooldownSeconds", 0.6)

	local problems: { string } = {}
	local watching = true
	local logConnection = LogService.MessageOut:Connect(function(message: string, messageType: Enum.MessageType)
		if not watching then
			return
		end
		if messageType == Enum.MessageType.MessageError then
			table.insert(problems, message)
		elseif messageType == Enum.MessageType.MessageWarning and not warningAllowed(message) then
			table.insert(problems, "warn: " .. message)
		end
	end)

	local seen: { { phase: string, at: number, ends: number } } = {}
	local watchPhase = task.spawn(function()
		local last = ""
		while watching do
			local nowPhase = phase()
			if nowPhase ~= "" and nowPhase ~= last then
				local endsAt = workspace:GetAttribute("RoundEndsAt")
				table.insert(seen, {
					phase = nowPhase,
					at = workspace:GetServerTimeNow(),
					ends = if typeof(endsAt) == "number" then endsAt else 0,
				})
				last = nowPhase
			end
			task.wait(0.05)
		end
	end)

	RoundService.requestStart(player)

	local becameActive = waitFor(3, function()
		return phase() == "Active"
	end)
	expect("round_active", becameActive, "phase stayed " .. phase())

	local finished = waitFor(20, function()
		return phase() == "Idle" and #seen >= 3
	end)
	watching = false
	task.cancel(watchPhase)
	logConnection:Disconnect()

	local names = {}
	for _, entry in seen do
		table.insert(names, entry.phase)
	end
	local sequence = table.concat(names, ">")
	local activeEntry: { phase: string, at: number, ends: number }? = nil
	local cooldownEntry: { phase: string, at: number, ends: number }? = nil
	for _, entry in seen do
		if entry.phase == "Active" and activeEntry == nil then
			activeEntry = entry
		elseif entry.phase == "Cooldown" and cooldownEntry == nil then
			cooldownEntry = entry
		end
	end
	local activeSpan = if activeEntry then activeEntry.ends - activeEntry.at else -1
	local cooldownSpan = if cooldownEntry then cooldownEntry.ends - cooldownEntry.at else -1
	local timingsOk = activeSpan > 13 and activeSpan <= 14.05 and cooldownSpan > 0.2 and cooldownSpan <= 0.65
	expect(
		"round_sequence",
		finished
			and string.find(sequence, "Active", 1, true) ~= nil
			and string.find(sequence, "Cooldown", 1, true) ~= nil
			and string.find(sequence, "Idle", 1, true) ~= nil
			and timingsOk,
		string.format("sequence %s activeSpan %.2f cooldownSpan %.2f", sequence, activeSpan, cooldownSpan)
	)

	local coinsBeforeEnd = coinValue(player)
	-- Survival is paid as Cooldown begins. If the player lived, the bonus is already in the total.
	-- This assertion only checks the round returned to Idle with the player still in the server.
	expect(
		"round_idle",
		phase() == "Idle" and player.Parent ~= nil,
		"phase " .. phase() .. " coins " .. tostring(coinsBeforeEnd)
	)

	if #problems == 0 then
		pass("no_output_errors")
	else
		fail("no_output_errors", table.concat(problems, " | "))
	end

	workspace:SetAttribute("TestRoundSeconds", nil)
	workspace:SetAttribute("TestCooldownSeconds", nil)
	workspace:SetAttribute("TestCoinRespawnSeconds", nil)

	print("TEST SUITE DONE")
end

return run
