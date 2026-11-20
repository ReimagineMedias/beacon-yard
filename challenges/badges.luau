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

local function run(ctx: { expect: ((name: string, ok: boolean, reason: string) -> ())? }?)
	local function expect(name: string, ok: boolean, reason: string)
		if type(ctx) == "table" and ctx.expect then
			ctx.expect(name, ok, reason)
		elseif ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end

	local Ids = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ids")) :: { [string]: unknown }
	local badgeId = Ids.BADGE_SHIELD_SAVE
	if typeof(badgeId) ~= "number" then
		expect(NAME, false, "Ids.BADGE_SHIELD_SAVE is missing")
		return
	end

	local server = ServerScriptService:FindFirstChild("Server")
	local moduleScript = server and server:FindFirstChild("BadgeAwards")
	local player = Players:GetPlayers()[1]
	if moduleScript == nil or not moduleScript:IsA("ModuleScript") or player == nil then
		expect(NAME, false, "BadgeAwards or a player is missing")
		return
	end
	local BadgeAwards = require(moduleScript) :: { award: (player: Player, key: string) -> string }

	local ok, first = pcall(BadgeAwards.award, player, "SHIELD_SAVE")
	if not ok then
		expect(NAME, false, "award errored: " .. tostring(first))
		return
	end
	local second = BadgeAwards.award(player, "SHIELD_SAVE")
	local rulesOk = if badgeId <= 0
		then first == "off" and second == "off"
		else (first == "queued" or first == "already") and second == "already"
	if rulesOk then
		expect(NAME, true, "")
	else
		expect(NAME, false, string.format("id %d gave %s then %s", badgeId, tostring(first), tostring(second)))
	end
end

return {
	name = "badges",
	milestone = "m12-money",
	run = run,
}
