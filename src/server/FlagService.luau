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
-- ConfigService is server-only and throws when the first load fails, so
-- the first call is in pcall. It can also be slow: in a place that is not
-- published it waits about 30 seconds before it gives up. So start() never
-- waits for it. The first load runs in its own thread, and until it lands
-- the game uses the defaults (event off, multiplier 1). A snapshot is a
-- picture of the config at one moment: it changes only when refresh() is
-- called, which the update signal below does as soon as Roblox reports a
-- newer version.
--
-- Reading a key the experience has not defined makes the engine itself
-- log "Config value not found for key". The game cannot silence that
-- warning, and it cannot list the defined keys. So it reads each key once
-- per snapshot version into a small cache, and every question below is
-- answered from the cache. After the first load it prints one line naming
-- the keys that are not set (see FlagService.missingLine).

local ConfigService = game:GetService("ConfigService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(script.Parent.Remotes)

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: {
	EVENT_DEFAULT_MULTIPLIER: number,
	EVENT_MAX_MULTIPLIER: number,
}

local FLAG_KEY = "scrap_rush"
local MULTIPLIER_KEY = "scrap_rush_multiplier"

local FlagService = {}
FlagService.deps = { "Remotes" }

-- The keys this service reads. Each is read once per snapshot version.
local KEYS = { FLAG_KEY, MULTIPLIER_KEY }

local started = false
local snapshot: ConfigSnapshot? = nil
local startSeconds = 0
-- The raw value of each key that is set, as of the last read. A key that
-- is not set has no entry.
local cache: { [string]: unknown } = {}

-- Pure: turns the two raw config values into a multiplier. Anything that
-- is not clearly "on" is a multiplier of 1.
function FlagService.multiplier(enabled: unknown, value: unknown): number
	if enabled ~= true then
		return 1
	end
	if typeof(value) == "number" and value == value then
		return math.clamp(value, 1, Config.EVENT_MAX_MULTIPLIER)
	end
	return Config.EVENT_DEFAULT_MULTIPLIER
end

-- Pure: the multiplier from a snapshot's two raw values, or 1 (the
-- default) while there is no snapshot yet.
function FlagService.effectiveMultiplier(loaded: boolean, enabled: unknown, value: unknown): number
	if not loaded then
		return 1
	end
	return FlagService.multiplier(enabled, value)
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

-- Reads every key this service uses, once, into the cache.
local function readKeys(current: ConfigSnapshot)
	table.clear(cache)
	for _, key in KEYS do
		cache[key] = current:GetValue(key)
	end
end

-- True when Experience Configs loaded. A test that needs real config
-- values skips when this is false.
function FlagService.available(): boolean
	return snapshot ~= nil
end

-- How many times a coin pickup pays right now.
function FlagService.coinMultiplier(): number
	local current = snapshot
	if current == nil then
		return FlagService.effectiveMultiplier(false, nil, nil)
	end
	return FlagService.effectiveMultiplier(true, cache[FLAG_KEY], cache[MULTIPLIER_KEY])
end

-- How long start() took, in seconds. A playtest checks that it did not
-- wait for the config.
function FlagService.startSeconds(): number
	return startSeconds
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
	local line = FlagService.missingLine(FlagService.missingKeys(KEYS, cache))
	if line ~= nil then
		print(line)
	end

	-- A new version is waiting. Taking it at once is right for a coin
	-- multiplier. A competitive value might wait for the end of a round.
	current.UpdateAvailable:Connect(function()
		FlagService.refresh()
	end)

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
