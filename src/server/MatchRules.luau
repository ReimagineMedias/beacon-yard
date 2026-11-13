--!strict

-- The rules of matchmaking, as plain functions with no Roblox services in
-- them. QueueService reads the queue and sends the messages; this module
-- only answers questions about what it read: is this queue entry valid,
-- is a group ready to go, is this message one of ours, what does the
-- leaderboard say. Everything that arrives from outside the server (a
-- queue entry, a message, teleport data) is checked here before it is
-- trusted.

export type QueueItem = {
	userId: number,
	-- os.time() when the player joined the queue.
	at: number,
}

export type MatchMessage = {
	-- A GUID that names the reserved server. Every lobby server teleports
	-- its own players to the same id, so they land in one server.
	serverId: string,
	userIds: { number },
}

export type BoardRow = {
	name: string,
	score: number,
}

local MAX_PLAYERS = 50

local MatchRules = {}

local function isWholeNumber(value: unknown): boolean
	return typeof(value) == "number" and value == value and value % 1 == 0 and value > 0 and value < 2 ^ 53
end

-- One entry read from the queue, or nil when it is not shaped like one.
function MatchRules.readItem(raw: unknown): QueueItem?
	if typeof(raw) ~= "table" then
		return nil
	end
	local record = raw :: { [string]: unknown }
	local userId = record.userId
	local at = record.at
	if not isWholeNumber(userId) or typeof(at) ~= "number" or at ~= at then
		return nil
	end
	return { userId = userId :: number, at = at }
end

-- Who goes into the next match, or nil to keep waiting. A full group
-- (size) goes at once. A smaller one goes when its oldest player has
-- waited waitSeconds, so nobody queues forever for a partner who never
-- comes. A player listed twice counts once.
function MatchRules.plan(items: { QueueItem }, now: number, size: number, waitSeconds: number): { number }?
	local group: { number } = {}
	local seen: { [number]: boolean } = {}
	local oldest = math.huge
	for _, item in items do
		if not seen[item.userId] and #group < size then
			seen[item.userId] = true
			table.insert(group, item.userId)
			oldest = math.min(oldest, item.at)
		end
	end
	if #group == 0 then
		return nil
	end
	if #group >= size or now - oldest >= waitSeconds then
		return group
	end
	return nil
end

-- A message from the match topic, or nil. Messages travel between
-- servers, so a bad one must not be able to teleport anyone anywhere.
function MatchRules.readMessage(raw: unknown): MatchMessage?
	if typeof(raw) ~= "table" then
		return nil
	end
	local record = raw :: { [string]: unknown }
	local serverId = record.serverId
	local userIds = record.userIds
	if typeof(serverId) ~= "string" or #serverId == 0 or #serverId > 64 then
		return nil
	end
	if typeof(userIds) ~= "table" then
		return nil
	end
	local list: { number } = {}
	for _, userId in userIds :: { unknown } do
		if not isWholeNumber(userId) then
			return nil
		end
		table.insert(list, userId :: number)
	end
	if #list == 0 or #list > MAX_PLAYERS then
		return nil
	end
	return { serverId = serverId, userIds = list }
end

-- How many players the match server should wait for, from the teleport
-- data the lobby attached. A player who arrives without any (they joined
-- the yard directly) is a match of one.
function MatchRules.expectedPlayers(teleportData: unknown): number
	if typeof(teleportData) ~= "table" then
		return 1
	end
	local expected = (teleportData :: { [string]: unknown }).expected
	if not isWholeNumber(expected) then
		return 1
	end
	return math.clamp(expected :: number, 1, MAX_PLAYERS)
end

-- The leaderboard as text: one line per row, best first. An empty board
-- says so instead of showing nothing.
function MatchRules.formatBoard(rows: { BoardRow }, limit: number): string
	if #rows == 0 then
		return "No scores yet"
	end
	local lines: { string } = {}
	for index, row in rows do
		if index > limit then
			break
		end
		table.insert(lines, string.format("%d. %s  %d", index, row.name, row.score))
	end
	return table.concat(lines, "\n")
end

return MatchRules
