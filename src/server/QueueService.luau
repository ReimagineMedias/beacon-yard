--!strict

-- The lobby's matchmaker. Three Roblox services share the work:
--
--   MemoryStoreQueue  the line players wait in. Every lobby server adds to
--                     the same queue, because a queue's name is global to
--                     the experience.
--   MessagingService  one lobby server forms a group and tells all the
--                     others, because the group's players may be in
--                     different lobby servers.
--   TeleportService   each lobby server sends its own players, to the same
--                     reserved server id, so they land together.
--
-- Every lobby server runs the matchmaker loop. That is safe because of how
-- a queue read works: ReadAsync hands the items to one caller and hides
-- them from everyone else until RemoveAsync, or until the hide time runs
-- out. If the group is not ready yet the items are simply left, and they
-- come back after QUEUE_HIDE_SECONDS. MatchRules decides when a group is
-- ready.
--
-- MemoryStore and MessagingService work only in a published place, and
-- the whole feature needs Ids.PLACE_ID and Ids.YARD_PLACE_ID. Without
-- them nothing here runs, and the queue prompt says why.

local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Remotes = require(script.Parent.Remotes)
local MatchRules = require(script.Parent.MatchRules)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlaceRole = require(Shared:WaitForChild("PlaceRole")) :: {
	configured: () -> boolean,
}
local Ids = require(Shared:WaitForChild("Ids")) :: {
	YARD_PLACE_ID: number,
}
local Config = require(Shared:WaitForChild("Config")) :: {
	MATCH_SIZE: number,
	MATCH_WAIT_SECONDS: number,
	MATCH_TICK_SECONDS: number,
	QUEUE_NAME: string,
	QUEUE_HIDE_SECONDS: number,
	QUEUE_ITEM_SECONDS: number,
	MATCH_TOPIC: string,
}

local TELEPORT_ATTEMPTS = 3

local QueueService = {}
QueueService.deps = { "LobbyBuilder", "Remotes" }

local started = false
local queue: MemoryStoreQueue? = nil
local waiting: { [Player]: boolean } = {}
local warned = false

local function warnOnce(message: string)
	if warned then
		return
	end
	warned = true
	warn(message)
end

local function toast(player: Player, text: string)
	Remotes.fireClient("Feedback", player, "toast", text)
end

local function getQueue(): MemoryStoreQueue?
	if queue ~= nil then
		return queue
	end
	local ok, result = pcall(function()
		return MemoryStoreService:GetQueue(Config.QUEUE_NAME, Config.QUEUE_HIDE_SECONDS)
	end)
	if not ok then
		warnOnce("MemoryStore unavailable (" .. tostring(result) .. "). The match queue is off in this place.")
		return nil
	end
	queue = result
	return queue
end

-- Adds the player to the line. Returns "queued", "already", "off" (the
-- place ids are not set) or "failed" (the queue did not take the entry).
function QueueService.join(player: Player): string
	if not PlaceRole.configured() then
		toast(player, "Matches are off: set PLACE_ID and YARD_PLACE_ID")
		return "off"
	end
	if waiting[player] then
		toast(player, "Already in the queue")
		return "already"
	end
	local line = getQueue()
	if line == nil then
		toast(player, "The queue is not available here")
		return "failed"
	end
	local entry: MatchRules.QueueItem = { userId = player.UserId, at = os.time() }
	local ok, err = pcall(function()
		line:AddAsync(entry, Config.QUEUE_ITEM_SECONDS)
	end)
	if not ok then
		warnOnce("Could not join the queue (" .. tostring(err) .. ").")
		toast(player, "Could not join the queue")
		return "failed"
	end
	waiting[player] = true
	toast(player, "In the queue. The next drill starts soon")
	return "queued"
end

-- Sends the players in this server to the match. Reserved servers can
-- fail to start on the first try, so it retries a few times.
local function sendToMatch(message: MatchRules.MatchMessage)
	local mine: { Player } = {}
	for _, userId in message.userIds do
		local player = Players:GetPlayerByUserId(userId)
		if player ~= nil then
			table.insert(mine, player)
		end
	end
	if #mine == 0 then
		return
	end

	local options = Instance.new("TeleportOptions")
	options.ReservedServerId = message.serverId
	options:SetTeleportData({ expected = #message.userIds })

	local ok = false
	local lastError = ""
	for attempt = 1, TELEPORT_ATTEMPTS do
		local success, result = pcall(function()
			return TeleportService:TeleportAsync(Ids.YARD_PLACE_ID, mine, options)
		end)
		if success then
			ok = true
			break
		end
		lastError = tostring(result)
		task.wait(attempt)
	end
	if not ok then
		warn("Teleport to the match failed (" .. lastError .. ").")
		for _, player in mine do
			waiting[player] = nil
			toast(player, "Could not reach the match. Join the queue again")
		end
	end
end

-- One round of matchmaking: read what is waiting, ask the rules, and if a
-- group is ready, tell every lobby server and remove the entries.
function QueueService.tryMatch()
	local line = getQueue()
	if line == nil then
		return
	end
	local ok, items, readId = pcall(function()
		return line:ReadAsync(Config.MATCH_SIZE, false, 0)
	end)
	if not ok or typeof(items) ~= "table" or #items == 0 then
		return
	end
	local entries: { MatchRules.QueueItem } = {}
	for _, raw in items :: { unknown } do
		local entry = MatchRules.readItem(raw)
		if entry ~= nil then
			table.insert(entries, entry)
		end
	end
	local group = MatchRules.plan(entries, os.time(), Config.MATCH_SIZE, Config.MATCH_WAIT_SECONDS)
	if group == nil then
		-- Not ready. The items come back after QUEUE_HIDE_SECONDS.
		return
	end
	local published = pcall(function()
		MessagingService:PublishAsync(Config.MATCH_TOPIC, {
			serverId = HttpService:GenerateGUID(false),
			userIds = group,
		})
	end)
	if published then
		pcall(function()
			line:RemoveAsync(readId)
		end)
	end
end

function QueueService.start(deps: { LobbyBuilder: { handles: () -> { queuePrompt: ProximityPrompt } } })
	if started then
		return
	end
	started = true

	if not PlaceRole.configured() then
		warn("[Ids] PLACE_ID or YARD_PLACE_ID is 0, so the match queue is off. Set both in Ids.local.luau.")
	end

	deps.LobbyBuilder.handles().queuePrompt.Triggered:Connect(function(player: Player)
		QueueService.join(player)
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		waiting[player] = nil
	end)

	TeleportService.TeleportInitFailed:Connect(function(player: Player, _result: Enum.TeleportResult, message: string)
		waiting[player] = nil
		toast(player, "Teleport failed: " .. message)
	end)

	if not PlaceRole.configured() then
		return
	end

	task.spawn(function()
		local ok, err = pcall(function()
			MessagingService:SubscribeAsync(Config.MATCH_TOPIC, function(packet: { Data: unknown, Sent: number })
				local message = MatchRules.readMessage(packet.Data)
				if message ~= nil then
					task.spawn(sendToMatch, message)
				end
			end)
		end)
		if not ok then
			warnOnce("MessagingService unavailable (" .. tostring(err) .. "). This server cannot start matches.")
		end
	end)

	task.spawn(function()
		while true do
			task.wait(Config.MATCH_TICK_SECONDS)
			QueueService.tryMatch()
		end
	end)
end

return QueueService
