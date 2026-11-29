--!strict

-- One source of truth for what a player's screen shows. The server keeps
-- a PlayerStateData table per player (coins, upgrades, shield, settings,
-- round, zone) and the client keeps a copy in its Store. Up to m14 the
-- HUD, the shop and the settings panel each listened to their own
-- leaderstats value or attribute; now they all read one store.
--
-- Changes are not sent one by one. set() marks the player dirty, and the
-- next Heartbeat diffs what was sent last against the current table
-- (StateDiff) and sends one message { kind = "diff", seq, ops } on the
-- State remote, to each dirty player. Every message has the player's next
-- number. A snapshot { kind = "snapshot", seq, state } goes out when
-- DataService has loaded the profile and whenever the client fires
-- StateSync (at start, or after it noticed a gap). NetMeter counts every
-- byte as "PlayerState". Each player's tables are cleaned through
-- PlayerScopes.
--
-- During m15 the services that already wrote attributes keep doing so:
-- PlayerState mirrors those attributes (ShieldCharges, SpeedPass, the
-- settings, the round) so no existing check changed. DataService writes
-- coins and speed straight into it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local State = require(Shared:WaitForChild("StateDiff"))
local Types = require(Shared:WaitForChild("Types"))
local Zones = require(Shared:WaitForChild("Zones"))

local NetMeter = require(script.Parent.NetMeter)
local PlayerScopes = require(script.Parent.PlayerScopes)
local Remotes = require(script.Parent.Remotes)
local RemoteGuard = require(script.Parent.RemoteGuard)

type PlayerStateData = Types.PlayerStateData
type Op = State.Op
type Message = State.Message

local ZONE_SECONDS = 0.5

local PlayerState = {}
PlayerState.deps = { "NetMeter", "PlayerScopes", "RemoteGuard", "Remotes" }

local states: { [Player]: PlayerStateData } = {}
local sent: { [Player]: PlayerStateData } = {}
local seqs: { [Player]: number } = {}
local dirty: { [Player]: boolean } = {}
local started = false

local function roundNow(): { phase: Types.RoundPhase, endsAt: number }
	local phase = workspace:GetAttribute("RoundPhase")
	local endsAt = workspace:GetAttribute("RoundEndsAt")
	return {
		phase = if phase == "Active" or phase == "Cooldown" then phase else "Idle",
		endsAt = if typeof(endsAt) == "number" then endsAt else 0,
	}
end

local function numberAttribute(player: Player, name: string): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

-- The state a player starts with, from what the server already knows.
function PlayerState.initial(player: Player): PlayerStateData
	return {
		coins = 0,
		boughtCoins = 0,
		speedOwned = false,
		speedPass = player:GetAttribute("SpeedPass") == true,
		shieldCharges = numberAttribute(player, "ShieldCharges"),
		settings = {
			ReducedMotion = player:GetAttribute("ReducedMotion") == true,
			LargeText = player:GetAttribute("LargeText") == true,
		},
		round = roundNow(),
		zone = "",
		wrenchTier = 0,
		shieldTier = 0,
		prestigeCount = 0,
		wrenchWear = 0,
		drills = 0,
		onboardingStep = 0,
		quests = {},
		streak = 0,
		streakGraceReady = true,
		beaconDamaged = workspace:GetAttribute("BeaconDamaged") == true,
		season = { id = "", label = "", kind = "", endsAt = 0, multiplier = 1 },
		ftueVariant = "pad_then_beacon",
		seasonXp = 0,
		seasonTier = 0,
	}
end

local function stateOf(player: Player): PlayerStateData
	local state = states[player]
	if state == nil then
		state = PlayerState.initial(player)
		states[player] = state
	end
	return state
end

-- A copy of the player's state. Change it through set, never directly.
function PlayerState.get(player: Player): PlayerStateData
	return State.copy(stateOf(player))
end

-- Sets one value by dotted path ("coins", "round.phase") and marks the
-- player for the next Heartbeat. Setting the same value is free. A table
-- value is copied, so the caller can keep editing its own.
function PlayerState.set(player: Player, path: string, value: unknown)
	-- A player who left must not get a new entry back (a leak).
	if player.Parent ~= Players then
		return
	end
	local keys = string.split(path, ".")
	local node = (stateOf(player) :: unknown) :: { [string]: unknown }
	for index = 1, #keys - 1 do
		local nextNode = node[keys[index]]
		if typeof(nextNode) ~= "table" then
			error("PlayerState: no table at " .. path, 2)
		end
		node = nextNode :: { [string]: unknown }
	end
	local last = keys[#keys]
	if node[last] == value then
		return
	end
	node[last] = if typeof(value) == "table" then State.copy(value) else value
	dirty[player] = true
end

-- Sets the same value for every player (the round).
function PlayerState.setAll(path: string, value: unknown)
	for _, player in Players:GetPlayers() do
		PlayerState.set(player, path, value)
	end
end

local function send(player: Player, message: Message)
	Remotes.get("State"):FireClient(player, message)
	NetMeter.sentValue("PlayerState", message, 1)
end

-- The ops waiting for one player, without sending them. The tests use it
-- to check what the next frame would carry.
function PlayerState.pending(player: Player): { Op }
	local last = sent[player]
	if last == nil then
		return {}
	end
	return State.diff((last :: unknown) :: { [string]: unknown }, (stateOf(player) :: unknown) :: { [string]: unknown })
end

-- Sends the player's whole state with the next number. DataService calls
-- it when the profile has loaded, and it runs again whenever the client
-- fires StateSync. Everything dirty is in the snapshot, so the player is
-- clean afterwards.
function PlayerState.sendSnapshot(player: Player)
	if player.Parent ~= Players then
		return
	end
	local seq = (seqs[player] or 0) + 1
	seqs[player] = seq
	local current = stateOf(player)
	sent[player] = State.copy(current)
	dirty[player] = nil
	send(player, { kind = "snapshot", seq = seq, state = State.copy(current) })
end

-- Sends one diff for every dirty player, at most one each. A player who
-- has no snapshot yet waits for it: a diff would have nothing to apply to.
local function flush()
	for player in dirty do
		dirty[player] = nil
		if sent[player] ~= nil and player.Parent == Players then
			local ops = PlayerState.pending(player)
			if #ops > 0 then
				local seq = (seqs[player] or 0) + 1
				seqs[player] = seq
				sent[player] = State.copy(stateOf(player))
				send(player, { kind = "diff", seq = seq, ops = ops })
			end
		end
	end
end

local function mirror(player: Player)
	-- One cleanup per player, registered when they join.
	local scope = PlayerScopes.For(player)
	scope:Add(function()
		states[player] = nil
		sent[player] = nil
		dirty[player] = nil
		seqs[player] = nil
	end)
	local function watch(name: string, path: string, read: () -> unknown)
		PlayerState.set(player, path, read())
		scope:Connect(player:GetAttributeChangedSignal(name), function()
			PlayerState.set(player, path, read())
		end)
	end
	watch("SpeedPass", "speedPass", function()
		return player:GetAttribute("SpeedPass") == true
	end)
	watch("ShieldCharges", "shieldCharges", function()
		return numberAttribute(player, "ShieldCharges")
	end)
	for _, setting in { "ReducedMotion", "LargeText" } do
		watch(setting, "settings." .. setting, function()
			return player:GetAttribute(setting) == true
		end)
	end
end

local function updateZones()
	local zones = Content.zones()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if root ~= nil and root:IsA("BasePart") then
			PlayerState.set(player, "zone", Zones.at(zones, root.Position) or "")
		end
	end
end

function PlayerState.start()
	if started then
		return
	end
	started = true

	-- RemoteGuard lets StateSync through with no arguments, at most once
	-- in a while.
	RemoteGuard.connect("StateSync", function(player: Player)
		PlayerState.sendSnapshot(player)
	end)

	Players.PlayerAdded:Connect(mirror)
	for _, player in Players:GetPlayers() do
		mirror(player)
	end

	local function onRound()
		local round = roundNow()
		PlayerState.setAll("round.phase", round.phase)
		PlayerState.setAll("round.endsAt", round.endsAt)
	end
	workspace:GetAttributeChangedSignal("RoundPhase"):Connect(onRound)
	workspace:GetAttributeChangedSignal("RoundEndsAt"):Connect(onRound)

	-- The one Heartbeat connection: the zone every half second, and one
	-- diff per dirty player every frame.
	local sinceZone = 0
	RunService.Heartbeat:Connect(function(dt: number)
		debug.profilebegin("PlayerState")
		sinceZone += dt
		if sinceZone >= ZONE_SECONDS then
			sinceZone = 0
			updateZones()
		end
		flush()
		debug.profileend()
	end)
end

return PlayerState
