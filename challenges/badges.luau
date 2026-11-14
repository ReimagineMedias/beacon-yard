--!strict

-- Starts from m12-money.
-- Level 2 for the badges chapter: a third badge, SHIELD_SAVE, for the
-- first time a shield absorbs a drone hit. Run it from a bindable in the
-- server script's require cache (see the challenges README).
-- Ids.BADGE_SHIELD_SAVE must exist (0 in the repo), and BadgeAwards must
-- follow the same rules for it: off at 0, one try per session with an id.
-- Not part of the default suite.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local NAME = "badges_shield_save"

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
end

local function run(_ctx: unknown)
	local Ids = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ids")) :: { [string]: unknown }
	local badgeId = Ids.BADGE_SHIELD_SAVE
	if typeof(badgeId) ~= "number" then
		fail(NAME, "Ids.BADGE_SHIELD_SAVE is missing")
		return
	end

	local server = ServerScriptService:FindFirstChild("Server")
	local moduleScript = server and server:FindFirstChild("BadgeAwards")
	local player = Players:GetPlayers()[1]
	if moduleScript == nil or not moduleScript:IsA("ModuleScript") or player == nil then
		fail(NAME, "BadgeAwards or a player is missing")
		return
	end
	local BadgeAwards = require(moduleScript) :: { award: (player: Player, key: string) -> string }

	local ok, first = pcall(BadgeAwards.award, player, "SHIELD_SAVE")
	if not ok then
		fail(NAME, "award errored: " .. tostring(first))
		return
	end
	local second = BadgeAwards.award(player, "SHIELD_SAVE")
	local rulesOk = if badgeId <= 0
		then first == "off" and second == "off"
		else (first == "queued" or first == "already") and second == "already"
	if rulesOk then
		pass(NAME)
	else
		fail(NAME, string.format("id %d gave %s then %s", badgeId, tostring(first), tostring(second)))
	end
end

return {
	name = "badges",
	milestone = "m12-money",
	run = run,
}
