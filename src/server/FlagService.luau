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
-- the first call is in pcall. A snapshot is a picture of the config at one
-- moment: it changes only when refresh() is called, which the update
-- signal below does as soon as Roblox reports a newer version.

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

local started = false
local snapshot: ConfigSnapshot? = nil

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

-- True when Experience Configs loaded. A test that needs real config
-- values skips when this is false.
function FlagService.available(): boolean
	return snapshot ~= nil
end

-- How many times a coin pickup pays right now.
function FlagService.coinMultiplier(): number
	local current = snapshot
	if current == nil then
		return 1
	end
	return FlagService.multiplier(current:GetValue(FLAG_KEY), current:GetValue(MULTIPLIER_KEY))
end

-- Reads the newest values into the snapshot now.
function FlagService.refresh()
	local current = snapshot
	if current ~= nil then
		current:Refresh()
	end
end

function FlagService.start()
	if started then
		return
	end
	started = true

	local ok, result = pcall(function()
		return ConfigService:GetConfigAsync()
	end)
	if not ok then
		warn("[Flags] Experience configs are unavailable (" .. tostring(result) .. "). The event flag stays off.")
		return
	end
	local current = result :: ConfigSnapshot
	snapshot = current

	-- A new version is waiting. Taking it at once is right for a coin
	-- multiplier. A competitive value might wait for the end of a round.
	current.UpdateAvailable:Connect(function()
		current:Refresh()
	end)

	-- Tell everyone when the event starts or ends. The signal fires only
	-- after a refresh, and only when the flag's value really changed.
	current:GetValueChangedSignal(FLAG_KEY):Connect(function(value: unknown)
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

return FlagService
