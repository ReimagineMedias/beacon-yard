--!strict

-- Every value the live team can change without shipping a new version
-- (m17). They live in Experience Configs; FlagService reads them, and this
-- table says what each key means, its type, its default and its limits.
-- A config that is missing, the wrong type or out of range falls back to
-- the default or is clamped, so a typo in the Creator Hub can never break
-- the economy or close the game by accident.
--
-- Kill switches are booleans that default to on. Only the boolean false
-- turns a feature off (IncidentOps.isShopEnabled, the incidents
-- challenge's rule): a missing value, junk, or a ConfigService outage
-- leaves it on, because failing closed would take the feature down for
-- everyone over a typo.

export type FlagType = "boolean" | "number" | "string" | "window"

-- A UTC window from a JSON config: { "startsAt": <unix>, "endsAt": <unix> }.
export type Window = { startsAt: number, endsAt: number }

export type Flag = {
	key: string,
	type: FlagType,
	default: boolean | number | string,
	min: number?,
	max: number?,
	-- True for a kill switch: on unless the value is exactly false.
	killSwitch: boolean?,
	-- For a string: the only values allowed; anything else is the default.
	oneOf: { string }?,
	-- For a kill switch a player can run into: what they are told when it
	-- is off. The service and RemoteGuard both show this text.
	paused: string?,
	doc: string,
}

local LiveFlags = {}

LiveFlags.FLAGS = {
	{ key = "scrap_rush", type = "boolean", default = false, doc = "Manual Scrap Rush on top of the season calendar" },
	{
		key = "scrap_rush_multiplier",
		type = "number",
		default = 2,
		min = 1,
		max = 5,
		doc = "How many times a pickup pays during a manual Scrap Rush",
	},
	{
		key = "scrap_rush_window",
		type = "window",
		default = false,
		doc = "Optional JSON { startsAt, endsAt } in Unix seconds: the manual Scrap Rush pays only inside [startsAt, endsAt)",
	},
	{
		key = "season_s01_enabled",
		type = "boolean",
		default = true,
		killSwitch = true,
		doc = "Season 1 runs: its calendar beats and its tier track",
	},
	{
		key = "season_s02_enabled",
		type = "boolean",
		default = true,
		killSwitch = true,
		doc = "Season 2 runs: its calendar beats and its tier track",
	},
	{
		key = "ftue_beam_hint",
		type = "string",
		default = "pad_then_beacon",
		oneOf = { "pad_then_beacon", "beacon_only" },
		doc = "Per-player FTUE experiment arm, read with GetConfigForPlayerAsync",
	},
	{
		key = "ftue_hint_delay",
		type = "number",
		default = 10,
		min = 3,
		max = 30,
		doc = "Per-player FTUE experiment: seconds before the step 3 wrench hint, read with GetConfigForPlayerAsync",
	},
	{
		key = "season_beat",
		type = "string",
		default = "",
		doc = "Force one beat of season.json on now (staging and drills); empty follows the dates",
	},
	{
		key = "shop_enabled",
		type = "boolean",
		default = true,
		killSwitch = true,
		paused = "Shop is paused for maintenance",
		doc = "Coin purchases in the shop",
	},
	{
		key = "upgrades_enabled",
		type = "boolean",
		default = true,
		killSwitch = true,
		paused = "Upgrades are paused for a moment",
		doc = "Upgrade tiers and the Rebuild",
	},
	{
		key = "quests_enabled",
		type = "boolean",
		default = true,
		killSwitch = true,
		paused = "Quest rewards are paused for a moment",
		doc = "Claiming quest rewards",
	},
	{
		key = "offers_enabled",
		type = "boolean",
		default = true,
		killSwitch = true,
		doc = "Post-drill contextual offers",
	},
	{
		key = "coop_enabled",
		type = "boolean",
		default = true,
		killSwitch = true,
		paused = "The beacon repair is paused for a moment",
		doc = "The two-player beacon repair",
	},
	{
		key = "exchange_enabled",
		type = "boolean",
		default = true,
		killSwitch = true,
		paused = "The exchange is paused for a moment",
		doc = "Listing and buying on the exchange",
	},
	{ key = "metrics_enabled", type = "boolean", default = true, killSwitch = true, doc = "The launch metrics feed" },
} :: { Flag }

local byKey: { [string]: Flag } = {}
for _, flag in LiveFlags.FLAGS do
	byKey[flag.key] = flag
end

function LiveFlags.flag(key: string): Flag?
	return byKey[key]
end

-- The kill switch key of a season: "s02" gives "season_s02_enabled".
function LiveFlags.seasonKey(seasonId: string): string
	return string.format("season_%s_enabled", seasonId)
end

-- Whether a season runs, given the config values by key (nil when unset).
-- Only that season's own switch counts: season_s02_enabled = false stops
-- Season 2 and leaves Season 1 alone, and the other way round. A season
-- with no declared switch stays on, so a typo in a season id stops nothing.
function LiveFlags.seasonRuns(seasonId: string, values: { [string]: unknown }): boolean
	local key = LiveFlags.seasonKey(seasonId)
	if byKey[key] == nil then
		return true
	end
	return LiveFlags.read(key, values[key]) == true
end

-- The kill switch keys, in table order.
function LiveFlags.killSwitches(): { string }
	local keys = {}
	for _, flag in LiveFlags.FLAGS do
		if flag.killSwitch then
			table.insert(keys, flag.key)
		end
	end
	return keys
end

-- What a player is told when the kill switch for feature ("shop" reads
-- shop_enabled) stops something they asked for. A switch without its own
-- text gets a general one. An undeclared feature errors, like read.
function LiveFlags.pausedMessage(feature: string): string
	local flag = byKey[feature .. "_enabled"]
	if flag == nil or not flag.killSwitch then
		error("LiveFlags: no kill switch named " .. feature .. "_enabled", 2)
	end
	return flag.paused or "That is paused for a moment"
end

-- The value to use for key, given the raw config value (nil when unset).
-- Unknown keys error, so a misspelt key in code fails its first test.
function LiveFlags.read(key: string, raw: unknown): boolean | number | string
	local flag = byKey[key]
	if flag == nil then
		error("LiveFlags: unknown flag " .. key, 2)
	end
	if flag.killSwitch then
		return raw ~= false
	end
	if flag.type == "window" then
		-- Read windows with LiveFlags.window; read() only says whether one is set.
		return LiveFlags.window(raw) ~= nil
	end
	if flag.type == "boolean" then
		return if typeof(raw) == "boolean" then raw else flag.default
	elseif flag.type == "number" then
		if typeof(raw) ~= "number" or raw ~= raw or raw == math.huge or raw == -math.huge then
			return flag.default
		end
		return math.clamp(raw, flag.min or -math.huge, flag.max or math.huge)
	end
	if typeof(raw) ~= "string" then
		return flag.default
	end
	local oneOf = flag.oneOf
	if oneOf ~= nil and table.find(oneOf, raw) == nil then
		return flag.default
	end
	return raw
end

local function finite(value: unknown): boolean
	return typeof(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- A window config as { startsAt, endsAt }, or nil when it is missing,
-- not finite numbers, or inverted (endsAt <= startsAt).
function LiveFlags.window(raw: unknown): Window?
	if typeof(raw) ~= "table" then
		return nil
	end
	local value = raw :: { [string]: unknown }
	local startsAt, endsAt = value.startsAt, value.endsAt
	if not finite(startsAt) or not finite(endsAt) then
		return nil
	end
	if (endsAt :: number) <= (startsAt :: number) then
		return nil
	end
	return { startsAt = startsAt :: number, endsAt = endsAt :: number }
end

-- True when now is inside the half-open window [startsAt, endsAt).
function LiveFlags.inWindow(window: Window, now: number): boolean
	return window.startsAt <= now and now < window.endsAt
end

return LiveFlags
