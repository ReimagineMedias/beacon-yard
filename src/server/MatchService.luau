--!strict

-- The yard's side of a match, for the Match place. The lobby teleports a
-- group here with teleport data that says how many players to expect.
-- This waits for them (or for a time limit), starts the drill, and when
-- the round is over, records each player's coin haul on the leaderboard
-- and sends everyone back to the lobby.
--
-- Profiles cross the teleport through ProfileStore's session lock: the
-- lobby server ends its session when the player leaves, and the match
-- server's StartSessionAsync waits for that, so two servers never hold
-- one profile. If the lobby server crashed, ProfileStore steals the lock
-- after its own timeout.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local MatchRules = require(script.Parent.MatchRules)
local DataService = require(script.Parent.DataService)
local LeaderboardService = require(script.Parent.LeaderboardService)
local Remotes = require(script.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ids = require(Shared:WaitForChild("Ids")) :: {
	PLACE_ID: number,
}
local Config = require(Shared:WaitForChild("Config")) :: {
	MATCH_JOIN_WAIT_SECONDS: number,
	MATCH_RETURN_SECONDS: number,
}

local MatchService = {}
MatchService.deps = { "DataService", "Remotes", "RoundService" }

local started = false

local function phase(): string
	local value = workspace:GetAttribute("RoundPhase")
	if typeof(value) == "string" then
		return value
	end
	return ""
end

local function waitFor(seconds: number, predicate: () -> boolean): boolean
	local deadline = os.clock() + seconds
	while os.clock() < deadline do
		if predicate() then
			return true
		end
		task.wait(0.25)
	end
	return predicate()
end

-- How many players the lobby said to expect. Every player in the group
-- carries the same teleport data, so the first one is enough.
local function expectedCount(player: Player): number
	local ok, joinData = pcall(function()
		return player:GetJoinData()
	end)
	if not ok or typeof(joinData) ~= "table" then
		return 1
	end
	return MatchRules.expectedPlayers((joinData :: { TeleportData: unknown }).TeleportData)
end

local function coinsOf(player: Player): number
	local ok, profile = pcall(DataService.get, player)
	if ok then
		return profile.coins
	end
	return 0
end

local function runMatch(requestStart: (player: Player) -> ())
	local first = Players:GetPlayers()[1]
	while first == nil do
		task.wait(0.5)
		first = Players:GetPlayers()[1]
	end
	local expected = expectedCount(first)

	waitFor(Config.MATCH_JOIN_WAIT_SECONDS, function()
		return #Players:GetPlayers() >= expected
	end)

	local before: { [Player]: number } = {}
	for _, player in Players:GetPlayers() do
		before[player] = coinsOf(player)
	end
	Remotes.fireAll("Feedback", "toast", "The drill starts now")
	requestStart(first)

	-- Active first, then back to Idle when the cooldown ends.
	waitFor(10, function()
		return phase() == "Active"
	end)
	while phase() ~= "Idle" do
		task.wait(0.5)
	end

	for player, startCoins in before do
		if player.Parent == Players then
			LeaderboardService.record(player, coinsOf(player) - startCoins)
		end
	end

	Remotes.fireAll("Feedback", "toast", "Back to the lobby")
	task.wait(Config.MATCH_RETURN_SECONDS)
	local going = Players:GetPlayers()
	if #going == 0 then
		return
	end
	local ok, err = pcall(function()
		return TeleportService:TeleportAsync(Ids.PLACE_ID, going)
	end)
	if not ok then
		warn("Teleport back to the lobby failed (" .. tostring(err) .. ").")
	end
end

function MatchService.start(deps: { RoundService: { requestStart: (player: Player) -> () } })
	if started then
		return
	end
	started = true
	-- RoundService.start installs the real requestStart, so call it through
	-- the table when the match begins.
	task.spawn(runMatch, function(player: Player)
		deps.RoundService.requestStart(player)
	end)
end

return MatchService
