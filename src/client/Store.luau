--!strict

-- The client's copy of PlayerState. It is the challenge's newStore
-- (StateDiff) connected to the State remote: a snapshot sets the whole
-- state, numbered diffs follow, and an old or skipped message changes
-- nothing. On a gap the client fires StateSync and the server answers
-- with a fresh snapshot. Screens read the store and never a leaderstats
-- value or an attribute of their own, so the HUD, the shop and the
-- settings panel always agree, and a player who joins mid-drill sees the
-- round as it is.
--
--   Store.get(path)           the value at a dotted path ("coins",
--                             "round.phase"); nil before the snapshot
--   Store.subscribe(key, fn)  calls fn(value) after a message changes
--                             that top-level key; returns an unsubscribe
--   Store.ready()             true once the first snapshot has arrived
--
-- Small helpers, so a screen does not meet nil before the snapshot:
--
--   Store.read<T>(path)       get, or the default for that path
--   Store.watch<T>(key, fn)   fn(read(key)) now, then like subscribe
--   Store.view()              the whole state, defaults filled in
--                             (do not change it)
--   Store.subscribeMany(keys, fn)
--                             calls fn() once, a moment after a message
--                             that changed any of the keys
--
-- Do not change what get, read or view return.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local State = require(Shared:WaitForChild("StateDiff"))
local Types = require(Shared:WaitForChild("Types"))

type PlayerStateData = Types.PlayerStateData

-- Ask again after this long if the fresh snapshot has not come.
local RESYNC_SECONDS = 5

local Store = {}

-- What every path holds until the first snapshot: the same zeros the
-- server starts with.
local DEFAULTS: PlayerStateData = {
	coins = 0,
	boughtCoins = 0,
	speedOwned = false,
	speedPass = false,
	shieldCharges = 0,
	settings = { ReducedMotion = false, LargeText = false },
	round = { phase = "Idle", endsAt = 0 },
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
	beaconDamaged = false,
	season = { id = "", label = "", kind = "", endsAt = 0, multiplier = 1 },
	ftueVariant = "pad_then_beacon",
	seasonXp = 0,
	seasonTier = 0,
}

local store = State.newStore()
local ready = false
local resyncAt = -math.huge
local started = false

function Store.get(path: string): unknown
	return store:get(path)
end

function Store.subscribe(key: string, fn: (unknown) -> ()): () -> ()
	return store:subscribe(key, fn)
end

-- True once the first snapshot has arrived.
function Store.ready(): boolean
	return ready
end

local function walk(root: unknown, path: string): unknown
	local node = root
	for _, part in string.split(path, ".") do
		if type(node) ~= "table" then
			return nil
		end
		node = (node :: { [string]: unknown })[part]
	end
	return node
end

-- The value at the path, or the default for it. The caller says the type.
function Store.read<T>(path: string): T
	local value = store:get(path)
	if value == nil then
		value = walk(DEFAULTS, path)
	end
	return value :: T
end

function Store.watch<T>(key: string, fn: (T) -> ()): () -> ()
	fn(Store.read(key))
	return store:subscribe(key, function()
		fn(Store.read(key))
	end)
end

-- Every top-level key, from the store or from the defaults.
function Store.view(): PlayerStateData
	local view: { [string]: unknown } = {}
	for key, default in (DEFAULTS :: unknown) :: { [string]: unknown } do
		local value = store:get(key)
		if value == nil then
			value = default
		end
		view[key] = value
	end
	return (view :: unknown) :: PlayerStateData
end

function Store.subscribeMany(keys: { string }, fn: () -> ()): () -> ()
	local pending = false
	local stops: { () -> () } = {}
	for _, key in keys do
		table.insert(
			stops,
			store:subscribe(key, function()
				if pending then
					return
				end
				pending = true
				task.defer(function()
					pending = false
					fn()
				end)
			end)
		)
	end
	return function()
		for _, stop in stops do
			stop()
		end
	end
end

local function isMessage(value: unknown): boolean
	if typeof(value) ~= "table" then
		return false
	end
	local message = value :: { [string]: unknown }
	return (message.kind == "snapshot" or message.kind == "diff") and typeof(message.seq) == "number"
end

function Store.start()
	if started then
		return
	end
	started = true
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local stateRemote = remotes:WaitForChild("State")
	local syncRemote = remotes:WaitForChild("StateSync")
	if not stateRemote:IsA("RemoteEvent") or not syncRemote:IsA("RemoteEvent") then
		warn("[Store] State and StateSync must be RemoteEvents")
		return
	end

	-- Asks for a fresh snapshot, at most once every RESYNC_SECONDS.
	local function resync()
		if os.clock() - resyncAt < RESYNC_SECONDS then
			return
		end
		resyncAt = os.clock()
		syncRemote:FireServer()
	end

	stateRemote.OnClientEvent:Connect(function(message: unknown)
		if not isMessage(message) then
			return
		end
		local result = store:receive(message :: State.Message)
		if result == "gap" then
			resync()
		elseif result == "applied" and (message :: State.Message).kind == "snapshot" then
			ready = true
		end
	end)

	-- The server also sends a snapshot when the profile has loaded; this
	-- asks for one in case this client connected after that.
	if Players.LocalPlayer ~= nil then
		resync()
	end
end

return Store
