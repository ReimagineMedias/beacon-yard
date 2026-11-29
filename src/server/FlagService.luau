--!strict

-- A feature flag is a value you can change while the game is running.
-- Roblox's Experience Configs hold them: you set a key to a value on the
-- Creator Hub (or through Open Cloud, see scripts/set-config.mjs and the
-- event workflow), publish it, and every server picks it up in about a
-- minute, with no new version of the game and no restart.
--
-- The one flag here is the Scrap Rush event, a double-coin weekend:
--
--   scrap_rush             boolean  the event is on
--   scrap_rush_multiplier  number   how many times the coin pickup pays
--
-- With the flag off, or with no Experience Config at all, the multiplier
-- is 1 and the game pays as it always did. A bad value in the config
-- cannot break the economy either: the multiplier is clamped (see
-- Config.EVENT_MAX_MULTIPLIER), and a flag that is not the boolean true
-- counts as off.
--
-- From m17 every live key is declared in LiveFlags (type, default,
-- limits): FlagService.value(key) reads any of them safely, and
-- FlagService.enabled("shop") reads the kill switch shop_enabled, which is
-- on unless the config says exactly false. FlagService.changed fires
-- (key, value) when a refresh changes a declared key, so the season and
-- the services react within one config read.
--
-- ConfigService is server-only and throws when the first load fails, so
-- the first call is in pcall. It can also be slow: in a place that is not
-- published it waits about 30 seconds before it gives up. So start() never
-- waits for it. The first load runs in its own thread, and until it lands
-- every key has its default (every kill switch on, the event off, the
-- documented fallbacks). When it lands, FlagService.changed fires once for
-- each key whose value is not its default, so the services that already
-- started (the season, for one) act on the real values. A snapshot is a
-- picture of the config at one moment: it changes only when refresh() is
-- called, which the update signal below does as soon as Roblox reports a
-- newer version.
--
-- Reading a key the experience has not defined makes the engine itself
-- log "Config value not found for key". The game cannot silence that
-- warning, and it cannot list the defined keys. So it reads every key in
-- LiveFlags.FLAGS once per snapshot version into a cache, and every
-- question below is answered from the cache. A player's own snapshot is
-- cached the same way, one read per key, until the player leaves. After
-- the first load one info line names the keys that are not set (see
-- FlagService.missingLine).

local ConfigService = game:GetService("ConfigService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(script.Parent.Remotes)
local PlayerScopes = require(script.Parent.PlayerScopes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LiveFlags = require(Shared:WaitForChild("LiveFlags"))
local Signal = require(Shared:WaitForChild("Signal"))

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: {
	EVENT_DEFAULT_MULTIPLIER: number,
	EVENT_MAX_MULTIPLIER: number,
}

local FLAG_KEY = "scrap_rush"
local MULTIPLIER_KEY = "scrap_rush_multiplier"

local FlagService = {}
FlagService.deps = { "PlayerScopes", "Remotes" }

-- Fires (key, value) after a refresh changed a key declared in LiveFlags.
FlagService.changed = Signal.new() :: Signal.Signal<string, unknown>

-- Fires (player, arm) once a player's own config snapshot has loaded. Read
-- any other per-player key then with FlagService.valueFor.
FlagService.variantLoaded = Signal.new() :: Signal.Signal<Player, string>

local started = false
local snapshot: ConfigSnapshot? = nil
local startSeconds = 0
-- Per-player snapshots for experiments; each player's scope empties it on leave.
local playerSnapshots: { [Player]: ConfigSnapshot } = {}
-- The raw value of each declared key that is set, as of the last read of
-- the main snapshot. A key that is not set has no entry.
local cache: { [string]: unknown } = {}
-- What each player's own snapshot said for the keys read so far: the
-- values that are set, and which keys were already read (a key that is not
-- set has no value, so `read` is what stops a second read).
local playerCache: { [Player]: { values: { [string]: unknown }, read: { [string]: boolean } } } = {}

-- Pure: turns the two raw config values into a multiplier. Anything that
-- is not clearly "on" is a multiplier of 1. A number that is NaN or
-- infinite falls back to the default; any other number is clamped to
-- [1, Config.EVENT_MAX_MULTIPLIER].
function FlagService.multiplier(enabled: unknown, value: unknown): number
	if enabled ~= true then
		return 1
	end
	if typeof(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge then
		return math.clamp(value, 1, Config.EVENT_MAX_MULTIPLIER)
	end
	return Config.EVENT_DEFAULT_MULTIPLIER
end

-- Pure: the manual Scrap Rush multiplier at `now`, gated by an optional
-- window config. No window means the flag alone decides; a window that is
-- malformed or inverted means the event is off (a broken schedule must
-- not pay out forever); a good window pays only inside [startsAt, endsAt).
function FlagService.windowedMultiplier(enabled: unknown, value: unknown, rawWindow: unknown, now: number): number
	local base = FlagService.multiplier(enabled, value)
	if rawWindow == nil or base == 1 then
		return base
	end
	local window = LiveFlags.window(rawWindow)
	if window == nil or not LiveFlags.inWindow(window, now) then
		return 1
	end
	return base
end

-- Pure: the declared keys whose value, read from `rawFor` (the raw config
-- value of a key, nil when unset), is not the value they have with no
-- snapshot. These are the keys FlagService.changed announces once when the
-- first snapshot lands late.
function FlagService.landedKeys(rawFor: (key: string) -> unknown): { string }
	local keys: { string } = {}
	for _, flag in LiveFlags.FLAGS do
		if LiveFlags.read(flag.key, rawFor(flag.key)) ~= LiveFlags.read(flag.key, nil) then
			table.insert(keys, flag.key)
		end
	end
	return keys
end

-- Pure: the declared keys that have no value, in declared order. These
-- are the keys the experience has not set, so the game uses defaults.
function FlagService.missingKeys(declared: { string }, values: { [string]: unknown }): { string }
	local missing: { string } = {}
	for _, key in declared do
		if values[key] == nil then
			table.insert(missing, key)
		end
	end
	return missing
end

-- Pure: the one info line for the keys that are not set, or nil when
-- every key is set.
function FlagService.missingLine(missing: { string }): string?
	if #missing == 0 then
		return nil
	end
	return string.format(
		"[Flags] Experience Configs: %d %s not set, using defaults: %s",
		#missing,
		if #missing == 1 then "key" else "keys",
		table.concat(missing, ", ")
	)
end

-- Pure: where a raw scrap_rush_window value stands at `now`: "unset"
-- (nil), "malformed" (not a table of two finite numbers, or inverted, so
-- the event is off), "upcoming", "active" or "past".
function FlagService.windowState(rawWindow: unknown, now: number): string
	if rawWindow == nil then
		return "unset"
	end
	local window = LiveFlags.window(rawWindow)
	if window == nil then
		return "malformed"
	end
	if LiveFlags.inWindow(window, now) then
		return "active"
	end
	return if now < window.startsAt then "upcoming" else "past"
end

-- The raw scrap_rush_window value now (nil when it is not set), from the
-- cache. A playtest reads it to know which state the window is in.
function FlagService.scrapRushWindow(): unknown
	return cache["scrap_rush_window"]
end

local function declaredKeys(): { string }
	local keys: { string } = {}
	for _, flag in LiveFlags.FLAGS do
		table.insert(keys, flag.key)
	end
	return keys
end

-- Reads every declared key once into the cache.
local function readKeys(current: ConfigSnapshot)
	table.clear(cache)
	for _, flag in LiveFlags.FLAGS do
		cache[flag.key] = current:GetValue(flag.key)
	end
end

-- The raw value of a key in a player's own snapshot, read at most once.
local function playerRaw(player: Player, key: string): unknown
	local own: ConfigSnapshot? = playerSnapshots[player]
	if own == nil then
		return nil
	end
	local entry = playerCache[player]
	if entry == nil then
		entry = { values = {}, read = {} }
		playerCache[player] = entry
	end
	if not entry.read[key] then
		entry.read[key] = true
		entry.values[key] = own:GetValue(key)
	end
	return entry.values[key]
end

-- How long start() took, in seconds. A playtest checks that it did not
-- wait for the config.
function FlagService.startSeconds(): number
	return startSeconds
end

-- True when Experience Configs loaded. A test that needs real config
-- values skips when this is false.
function FlagService.available(): boolean
	return snapshot ~= nil
end

-- How many times a coin pickup pays right now, from the manual Scrap Rush
-- (inside scrap_rush_window when one is set).
function FlagService.coinMultiplier(): number
	if snapshot == nil then
		return 1
	end
	return FlagService.windowedMultiplier(cache[FLAG_KEY], cache[MULTIPLIER_KEY], cache["scrap_rush_window"], os.time())
end

-- The shop kill switch: false only when shop_enabled is exactly false.
function FlagService.shopEnabled(): boolean
	return FlagService.enabled("shop")
end

-- A season's kill switch (season_<id>_enabled, such as season_s02_enabled).
-- With no argument it is Season 1's, season_s01_enabled. A season with no
-- declared switch stays on: a typo in a season id must not stop a season.
function FlagService.seasonEnabled(seasonId: string?): boolean
	local key = LiveFlags.seasonKey(seasonId or "s01")
	if LiveFlags.flag(key) == nil then
		return true
	end
	return FlagService.value(key) == true
end

-- The player's FTUE experiment arm ("pad_then_beacon" or "beacon_only"),
-- from their own config snapshot (GetConfigForPlayerAsync applies the
-- experiments running for that player and enrols them). Before it loads,
-- or without Experience Configs, the default arm.
function FlagService.ftueVariant(player: Player): string
	return LiveFlags.read("ftue_beam_hint", playerRaw(player, "ftue_beam_hint")) :: string
end

-- The value of a LiveFlags key for one player, from their own config
-- snapshot (the experiment arm they are in). Before the snapshot loads, or
-- without Experience Configs, the flag's default.
function FlagService.valueFor(player: Player, key: string): boolean | number | string
	return LiveFlags.read(key, playerRaw(player, key))
end

-- The value of a LiveFlags key now: the config's value when it is the
-- right type and in range, else the flag's default.
function FlagService.value(key: string): boolean | number | string
	return LiveFlags.read(key, cache[key])
end

-- A kill switch: true unless the config sets <feature>_enabled to false.
function FlagService.enabled(feature: string): boolean
	return FlagService.value(feature .. "_enabled") == true
end

-- Reads the newest values into the snapshot now, and into the cache.
function FlagService.refresh()
	local current = snapshot
	if current ~= nil then
		current:Refresh()
		readKeys(current)
	end
end

local function loadSnapshot()
	local ok, result = pcall(function()
		return ConfigService:GetConfigAsync()
	end)
	if not ok then
		warn("[Flags] Experience configs are unavailable (" .. tostring(result) .. "). The event flag stays off.")
		return
	end
	local current = result :: ConfigSnapshot
	readKeys(current)
	snapshot = current
	local line = FlagService.missingLine(FlagService.missingKeys(declaredKeys(), cache))
	if line ~= nil then
		print(line)
	end

	-- Each player's own snapshot, for experiments such as ftue_beam_hint.
	-- variantLoaded tells SeasonService, which puts the arm in PlayerState
	-- for the client's FTUE guide (a signal: PlayerState sits above us).
	local function loadPlayer(player: Player)
		PlayerScopes.For(player):Add(function()
			playerSnapshots[player] = nil
			playerCache[player] = nil
		end)
		local loaded, own = pcall(function()
			return ConfigService:GetConfigForPlayerAsync(player)
		end)
		if loaded and player.Parent == Players then
			playerSnapshots[player] = own
			FlagService.variantLoaded:Fire(player, FlagService.ftueVariant(player))
		end
	end
	Players.PlayerAdded:Connect(loadPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(loadPlayer, player)
	end

	-- A new version is waiting. Taking it at once is right for a coin
	-- multiplier. A competitive value might wait for the end of a round.
	current.UpdateAvailable:Connect(function()
		FlagService.refresh()
	end)

	for _, flag in LiveFlags.FLAGS do
		current:GetValueChangedSignal(flag.key):Connect(function(value: unknown)
			cache[flag.key] = value
			FlagService.changed:Fire(flag.key, FlagService.value(flag.key))
		end)
	end

	-- Tell everyone when the event starts or ends. The signal fires only
	-- after a refresh, and only when the flag's value really changed.
	current:GetValueChangedSignal(FLAG_KEY):Connect(function(value: unknown)
		cache[FLAG_KEY] = value
		if value == true then
			Remotes.fireAll(
				"Feedback",
				"toast",
				string.format("Scrap Rush! Coins pay x%g", FlagService.coinMultiplier())
			)
		else
			Remotes.fireAll("Feedback", "toast", "Scrap Rush is over")
		end
	end)

	-- The snapshot landed after the services that started with defaults.
	-- Say once which keys are not at their defaults now.
	local function rawOf(flagKey: string): unknown
		return cache[flagKey]
	end
	for _, landed in FlagService.landedKeys(rawOf) do
		FlagService.changed:Fire(landed, FlagService.value(landed))
	end
end

-- Returns at once. The config loads in its own thread (see the header).
function FlagService.start()
	if started then
		return
	end
	started = true
	local began = os.clock()
	task.spawn(loadSnapshot)
	startSeconds = os.clock() - began
end

return FlagService
