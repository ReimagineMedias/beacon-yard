--!strict

-- Badges are awarded by the server only, through BadgeService. The rules
-- that keep an award safe:
--
--   The badge id is not 0 (Ids.luau). At 0 the award is off.
--   Each badge is tried once per player per server, so a loop cannot
--   spend the rate limit (50 + 35 per player, per minute).
--   The badge is enabled (GetBadgeInfoAsync().IsEnabled) and the player
--   does not have it yet (UserHasBadgeAsync).
--   The player is still in the server.
--   Every BadgeService call is in pcall, and runs on its own thread, so
--   a slow web call never holds up the round or the swing that earned it.
--
-- A failed award is printed, not warned, and forgotten for this session,
-- so the next trigger tries again. Studio and unpublished places often
-- refuse badge calls, and that is not a bug in the game.

local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ids = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ids"))
local PlayerScopes = require(script.Parent.PlayerScopes)

export type BadgeKey = "FIRST_DRILL" | "DRONE_DOWN"
-- off: the id is 0. already: tried this session. queued: the award runs now.
export type AwardResult = "off" | "already" | "queued"

local BADGE_IDS: { [BadgeKey]: number } = {
	FIRST_DRILL = Ids.BADGE_FIRST_DRILL,
	DRONE_DOWN = Ids.BADGE_DRONE_DOWN,
}

local BadgeAwards = {}
BadgeAwards.deps = { "PlayerScopes" }

-- Each player's scope removes their entry when they leave.
local tried: { [Player]: { [BadgeKey]: boolean } } = {}
local enabled: { [number]: boolean } = {}
local started = false

local function isEnabled(badgeId: number): boolean
	local known = enabled[badgeId]
	if known ~= nil then
		return known
	end
	local ok, info = pcall(function()
		return BadgeService:GetBadgeInfoAsync(badgeId)
	end)
	if not ok or typeof(info) ~= "table" then
		return false
	end
	local on = (info :: { IsEnabled: unknown }).IsEnabled == true
	enabled[badgeId] = on
	return on
end

local function grant(player: Player, key: BadgeKey, badgeId: number)
	local function forget(reason: string)
		local list = tried[player]
		if list then
			list[key] = nil
		end
		print("[Badges] " .. key .. " was not awarded: " .. reason)
	end
	if not isEnabled(badgeId) then
		forget("the badge is disabled or its info did not load")
		return
	end
	local hasOk, has = pcall(function()
		return BadgeService:UserHasBadgeAsync(player.UserId, badgeId)
	end)
	if not hasOk then
		forget(tostring(has))
		return
	end
	if has == true or player.Parent ~= Players then
		return
	end
	local awardOk, result = pcall(function()
		return BadgeService:AwardBadgeAsync(player.UserId, badgeId)
	end)
	if not awardOk or result ~= true then
		forget(tostring(result))
	end
end

function BadgeAwards.award(player: Player, key: BadgeKey): AwardResult
	local badgeId = BADGE_IDS[key]
	if badgeId <= 0 then
		return "off"
	end
	local list = tried[player]
	if list == nil then
		list = {}
		tried[player] = list
	end
	if list[key] then
		return "already"
	end
	list[key] = true
	task.spawn(grant, player, key, badgeId)
	return "queued"
end

local function onPlayerAdded(player: Player)
	PlayerScopes.For(player):Add(function()
		tried[player] = nil
	end)
end

function BadgeAwards.start()
	if started then
		return
	end
	started = true
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	local off: { string } = {}
	for key, badgeId in BADGE_IDS do
		if badgeId <= 0 then
			table.insert(off, "BADGE_" .. key)
		end
	end
	if #off > 0 then
		table.sort(off)
		warn("[Ids] " .. table.concat(off, ", ") .. " is 0, so that badge is never awarded. Set it in Ids.local.luau.")
	end
end

return BadgeAwards
