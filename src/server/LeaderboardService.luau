--!strict

-- The best matches, kept in an OrderedDataStore: a DataStore whose values
-- are whole numbers and can be read back sorted. The key is the player's
-- UserId and the value is their best coin haul in one match. The match
-- server writes (record), the lobby reads (rows) and draws the board.
--
-- An OrderedDataStore, like any DataStore, throws in an unpublished place.
-- Every call is in pcall, the first failure warns once, and the board
-- says the scores are unavailable instead of staying blank.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchRules = require(script.Parent.MatchRules)
local DeviceTrustService = require(script.Parent.DeviceTrustService)

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: {
	LEADERBOARD_STORE_NAME: string,
	LEADERBOARD_SIZE: number,
	LEADERBOARD_REFRESH_SECONDS: number,
}

local LeaderboardService = {}
LeaderboardService.deps = { "LobbyBuilder" }

local store: OrderedDataStore? = nil
local storeName = Config.LEADERBOARD_STORE_NAME
local names: { [number]: string } = {}
local warned = false

local function warnOnce(message: string)
	if warned then
		return
	end
	warned = true
	warn(message)
end

local function getStore(): OrderedDataStore?
	if store ~= nil then
		return store
	end
	local ok, result = pcall(function()
		return DataStoreService:GetOrderedDataStore(storeName)
	end)
	if not ok then
		warnOnce("Leaderboard unavailable (" .. tostring(result) .. "). Scores are not saved or shown in this place.")
		return nil
	end
	store = result
	return store
end

-- Test only: point the service at a throwaway store, or at the real one
-- again with nil, so a check never touches the real leaderboard.
function LeaderboardService.useStore(name: string?)
	storeName = name or Config.LEADERBOARD_STORE_NAME
	store = nil
end

-- Keeps the best score. The update function hands back the old value when
-- the new score is no better, so a worse match never overwrites a better
-- one. Returns true when the call went through, whether or not the value
-- changed.
function LeaderboardService.record(player: Player, score: number): boolean
	-- Device Trust: a best score everyone sees needs a device Roblox has
	-- verified, Standard or Full (DeviceTrust.POLICY.leaderboard). Unknown
	-- devices still play; their scores stay off the board.
	if not DeviceTrustService.allows(player, "leaderboard") then
		print("[Leaderboard] score from " .. tostring(player.UserId) .. " not recorded: device trust")
		return false
	end
	local ordered = getStore()
	local whole = math.floor(score)
	if ordered == nil or whole <= 0 then
		return false
	end
	local ok, err = pcall(function()
		ordered:UpdateAsync(tostring(player.UserId), function(previous: number?): number
			if previous ~= nil and previous >= whole then
				return previous
			end
			return whole
		end)
	end)
	if not ok then
		warnOnce("Could not save the score for " .. tostring(player.UserId) .. " (" .. tostring(err) .. ").")
	end
	return ok
end

local function nameOf(userId: number): string
	local cached = names[userId]
	if cached ~= nil then
		return cached
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local shown = if ok and typeof(name) == "string" then name else "Player " .. tostring(userId)
	names[userId] = shown
	return shown
end

-- The top scores, best first, or nil when the store cannot be read.
function LeaderboardService.rows(): { MatchRules.BoardRow }?
	local ordered = getStore()
	if ordered == nil then
		return nil
	end
	local ok, page = pcall(function()
		return ordered:GetSortedAsync(false, Config.LEADERBOARD_SIZE):GetCurrentPage()
	end)
	if not ok then
		warnOnce("Could not read the leaderboard (" .. tostring(page) .. ").")
		return nil
	end
	local rows: { MatchRules.BoardRow } = {}
	for _, entry in page :: { { key: string, value: number } } do
		local userId = tonumber(entry.key)
		if userId ~= nil and typeof(entry.value) == "number" then
			table.insert(rows, { name = nameOf(userId), score = entry.value })
		end
	end
	return rows
end

local function refresh(label: TextLabel)
	local rows = LeaderboardService.rows()
	if rows == nil then
		label.Text = "Scores are not available here"
		return
	end
	label.Text = MatchRules.formatBoard(rows, Config.LEADERBOARD_SIZE)
end

-- Draws the board now and again every LEADERBOARD_REFRESH_SECONDS. The
-- limit on OrderedDataStore reads is why this is a minute, not a second.
function LeaderboardService.start(deps: { LobbyBuilder: { handles: () -> { board: TextLabel } } })
	local label = deps.LobbyBuilder.handles().board
	task.spawn(function()
		while label.Parent ~= nil do
			refresh(label)
			task.wait(Config.LEADERBOARD_REFRESH_SECONDS)
		end
	end)
end

return LeaderboardService
