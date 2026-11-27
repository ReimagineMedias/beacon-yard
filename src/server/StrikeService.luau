--!strict

-- Strikes that outlive the server (m15). ExploitWatch (the exploit-ops
-- challenge, now in the game) turns suspicious requests into weighted
-- strikes and a verdict: log, kick or ban. Up to m14 its strikes lived in
-- one server's memory, so a cheater who rejoined another server started
-- clean. Here every strike is:
--
--   kept in the player's StrikeLedger record on this server,
--   sent to every other server on MessagingService (Config.STRIKE_TOPIC),
--     which merges it in if that player is there,
--   saved to the strike DataStore with UpdateAsync and a merge, so two
--     servers writing at once both keep their strikes.
--
-- The verdict acts only when Config.STRIKES_ENFORCE is true. Until then
-- every strike is logged and nothing happens to the player: a new
-- detection rule should watch real traffic before it may kick anyone.
-- Failures print [Strikes] and never warn, so a place without DataStore
-- or MessagingService access keeps running.

local HttpService = game:GetService("HttpService")
local DataStoreService = game:GetService("DataStoreService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local ExploitWatch = require(script.Parent.ExploitWatch)
local StrikeLedger = require(script.Parent.StrikeLedger)
local PlayerScopes = require(script.Parent.PlayerScopes)
local Analytics = require(script.Parent.Analytics)
local RemoteGuard = require(script.Parent.RemoteGuard)

type Record = StrikeLedger.Record

local StrikeService = {}
StrikeService.deps = { "Analytics", "PlayerScopes", "RemoteGuard" }

-- Each player's scope removes their entries when they leave.
local ledgers: { [Player]: Record } = {}
local unsaved: { [Player]: boolean } = {}
local store: DataStore? = nil
local started = false

local function note(message: string)
	print("[Strikes] " .. message)
end

local function serverId(): string
	return if game.JobId ~= "" then game.JobId else "studio"
end

local function key(userId: number): string
	return "u_" .. tostring(userId)
end

local function ledgerOf(player: Player): Record
	return ledgers[player] or StrikeLedger.empty()
end

-- ExploitWatch scores { kind, at } strikes; the ledger's also carry the
-- server that saw them.
local function watchRecord(record: Record): ExploitWatch.Record
	local strikes: { ExploitWatch.Strike } = {}
	for _, strike in record.strikes do
		table.insert(strikes, { kind = strike.kind, at = strike.at })
	end
	return { strikes = strikes }
end

-- The player's strikes on this server, merged with what other servers sent.
function StrikeService.record(player: Player): Record
	return ledgerOf(player)
end

function StrikeService.score(player: Player): number
	return ExploitWatch.score(watchRecord(ledgerOf(player)), os.time())
end

local function act(player: Player, verdict: ExploitWatch.Verdict)
	if verdict == "log" or not Config.STRIKES_ENFORCE then
		return
	end
	if verdict == "kick" then
		player:Kick("Disconnected by the server's cheat checks. Rejoin to keep playing.")
		return
	end
	local record = ledgerOf(player)
	local caseId = string.sub(HttpService:GenerateGUID(false), 1, 8)
	local config = ExploitWatch.banConfig(player.UserId, watchRecord(record), os.time(), record.bans, caseId)
	local ok, err = pcall(function()
		Players:BanAsync(config)
	end)
	if ok then
		ledgers[player] = { strikes = record.strikes, bans = record.bans + 1 }
		unsaved[player] = true
	else
		note("ban failed for case " .. caseId .. ": " .. tostring(err))
	end
end

-- Records one strike against player, shares it, and returns the verdict
-- for the new score. Every call logs; only STRIKES_ENFORCE acts on it.
function StrikeService.add(player: Player, kind: ExploitWatch.Kind): ExploitWatch.Verdict
	if player.Parent ~= Players then
		return "log"
	end
	local now = os.time()
	-- A GUID per strike: merge dedupes on it, so two strikes of one kind in
	-- the same second stay two.
	local strike: StrikeLedger.Strike =
		{ id = HttpService:GenerateGUID(false), kind = kind, at = now, server = serverId() }
	ledgers[player] = StrikeLedger.add(ledgerOf(player), strike)
	unsaved[player] = true
	local score = ExploitWatch.score(watchRecord(ledgerOf(player)), now)
	local verdict: ExploitWatch.Verdict = ExploitWatch.verdict(score)
	Analytics.log(player, "exploit_strike", ExploitWatch.WEIGHTS[kind])
	if started then
		task.spawn(function()
			local ok, err = pcall(function()
				MessagingService:PublishAsync(Config.STRIKE_TOPIC, StrikeLedger.encodeMessage(player.UserId, strike))
			end)
			if not ok then
				note("publish failed: " .. tostring(err))
			end
		end)
	end
	act(player, verdict)
	return verdict
end

-- Merges a strike another server sent. Returns true when it was for a
-- player on this server.
function StrikeService.receive(raw: unknown): boolean
	local userId, strike = StrikeLedger.decodeMessage(raw)
	if userId == nil or strike == nil or strike.server == serverId() then
		return false
	end
	local player = Players:GetPlayerByUserId(userId)
	if player == nil then
		return false
	end
	ledgers[player] =
		StrikeLedger.merge(ledgerOf(player), { strikes = { strike }, bans = 0 }, os.time(), ExploitWatch.WINDOW_SECONDS)
	act(player, ExploitWatch.verdict(StrikeService.score(player)))
	return true
end

local function load(player: Player)
	PlayerScopes.For(player):Add(function()
		ledgers[player] = nil
		unsaved[player] = nil
	end)
	local current = store
	if current == nil then
		return
	end
	local ok, raw = pcall(function()
		return current:GetAsync(key(player.UserId))
	end)
	if not ok then
		note("load failed: " .. tostring(raw))
		return
	end
	if player.Parent == Players then
		ledgers[player] =
			StrikeLedger.merge(ledgerOf(player), StrikeLedger.read(raw), os.time(), ExploitWatch.WINDOW_SECONDS)
	end
end

-- Writes the player's strikes with UpdateAsync. The transform merges the
-- stored record with ours, so a strike another server saved meanwhile is
-- kept, not overwritten. The unsaved flag is cleared before the write, so a
-- strike added while it runs marks the record again; a failed write marks
-- it again too, so the next periodic save retries it.
function StrikeService.save(player: Player): boolean
	local current = store
	if current == nil or not unsaved[player] then
		return false
	end
	unsaved[player] = nil
	local mine = ledgerOf(player)
	local ok, err = pcall(function()
		current:UpdateAsync(key(player.UserId), function(old: unknown)
			local merged = StrikeLedger.merge(StrikeLedger.read(old), mine, os.time(), ExploitWatch.WINDOW_SECONDS)
			return merged
		end)
	end)
	if not ok then
		note("save failed: " .. tostring(err))
		-- A player who has left has no next save: their scope cleared the
		-- record already.
		if player.Parent == Players then
			unsaved[player] = true
		end
	end
	return ok
end

function StrikeService.start()
	if started then
		return
	end
	started = true

	local opened, result = pcall(function()
		return DataStoreService:GetDataStore(Config.STRIKE_STORE_NAME)
	end)
	if opened then
		store = result
	else
		note("strike store unavailable: " .. tostring(result))
	end

	task.spawn(function()
		local ok, err = pcall(function()
			MessagingService:SubscribeAsync(Config.STRIKE_TOPIC, function(message: { Data: unknown })
				StrikeService.receive(message.Data)
			end)
		end)
		if not ok then
			note("subscribe failed: " .. tostring(err))
		end
	end)

	-- Rejections the remote guard counts as strikes.
	RemoteGuard.strikes:Connect(function(player: Player, kind: ExploitWatch.Kind)
		StrikeService.add(player, kind)
	end)

	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		StrikeService.save(player)
	end)
	task.spawn(function()
		while true do
			task.wait(Config.STRIKE_SAVE_SECONDS)
			for player in unsaved do
				task.spawn(StrikeService.save, player)
			end
		end
	end)
end

return StrikeService
