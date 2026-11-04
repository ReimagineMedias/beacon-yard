--!strict

-- These tests run inside a real Play session. They move the live
-- character, call the server functions the game calls, and read what the
-- game actually publishes. Nothing here is mocked. The server script
-- requires this module and exposes ServerScriptService.RunGameTests;
-- invoke that from the server command bar. Requiring it does nothing.
-- Test-only override, read when a coin respawn begins:
-- workspace.TestCoinRespawnSeconds. The game never sets it, and
-- Config.luau itself stays at the real numbers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: {
	COIN_VALUE: number,
	COIN_RESPAWN_SECONDS: number,
}

-- The server creates these in Remotes.init before any client asks.
local EXPECTED_REMOTES = { "Feedback" }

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
		Config.COIN_VALUE == 5 and Config.COIN_RESPAWN_SECONDS == 4,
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

	print("TEST SUITE DONE")
end

return run
