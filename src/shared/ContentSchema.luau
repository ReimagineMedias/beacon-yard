--!strict

-- The rules every plain row file in Shared/data must follow. Designers
-- edit the JSON there; nobody edits a price in code. One schema serves
-- four readers: Content.luau checks the data when the game boots,
-- `lune run scripts/check-data` checks it in CI, the Yard Zone plugin
-- checks a zone before it exports it, and the same schema writes the row
-- types in GeneratedTypes.luau (`lune run scripts/check-data --write`),
-- so code that reads a row gets a real type for it.
--
-- items.json and enemies.json are not here. They are objects, not plain
-- row lists, and ContentRules checks them (shape and design rules).
-- This module only describes their row types for GeneratedTypes.
--
-- A file is a list of rows. Each row has an `id` that is unique in its
-- file, and fields with a type and limits. `requiredIds` are rows the game
-- reads by name, so deleting one is an error, not a crash in Play.
-- This module is pure: no Roblox services; its one require, SeasonPlan,
-- is pure too.

local SeasonPlan = require(script.Parent.SeasonPlan)

export type FieldType = "string" | "number" | "boolean" | "vec3"

export type Field = {
	name: string,
	type: FieldType,
	optional: boolean?,
	min: number?,
	max: number?,
	integer: boolean?,
	oneOf: { string }?,
	-- For vec3: every component must be above this.
	positive: boolean?,
	doc: string,
}

export type Row = { [string]: unknown }

export type FileSchema = {
	name: string,
	rowType: string,
	doc: string,
	requiredIds: { string },
	fields: { Field },
	-- Rules across rows, run once every row is valid on its own.
	check: ((rows: { Row }) -> { string })?,
}

local ContentSchema = {}

local ID: Field = { name = "id", type = "string", doc = "Unique name of the row in this file" }

ContentSchema.FILES = {
	{
		name = "rewards",
		rowType = "RewardRow",
		doc = "Coins paid out by the game",
		requiredIds = { "CoinPickup", "SurvivalBonus", "CoinPack", "BeaconRepair" },
		fields = {
			ID,
			{ name = "coins", type = "number", min = 0, max = 100000, integer = true, doc = "Coins paid" },
		},
	},
	{
		name = "zones",
		rowType = "ZoneRow",
		doc = "Named boxes in the yard; the Yard Zone plugin edits these",
		requiredIds = { "Yard" },
		fields = {
			ID,
			{ name = "label", type = "string", doc = "Name shown in the HUD" },
			{ name = "center", type = "vec3", doc = "Centre of the box in studs" },
			{ name = "size", type = "vec3", positive = true, doc = "Size of the box in studs" },
			{ name = "landmark", type = "boolean", doc = "Seen from spawn; first-time players steer by it" },
		},
		-- Every zone must sit inside the Yard box, or the HUD would name a
		-- place nobody can stand in.
		check = function(rows: { Row }): { string }
			local yard: Row? = nil
			for _, row in rows do
				if row.id == "Yard" then
					yard = row
				end
			end
			local problems = {}
			if yard == nil then
				return problems
			end
			local yc = yard.center :: { number }
			local ys = yard.size :: { number }
			for index, row in rows do
				if row.id ~= "Yard" then
					local c = row.center :: { number }
					local s = row.size :: { number }
					for axis = 1, 3 do
						if math.abs(c[axis] - yc[axis]) + s[axis] / 2 > ys[axis] / 2 + 1e-6 then
							table.insert(
								problems,
								string.format("zones[%d]: %s reaches outside the Yard", index, tostring(row.id))
							)
							break
						end
					end
				end
			end
			return problems
		end,
	},
	{
		name = "upgrades",
		rowType = "UpgradeRow",
		doc = "Tiered upgrades bought with coins (m16); tier costs follow ProgressionCurves",
		requiredIds = { "Wrench", "DroneShield" },
		fields = {
			ID,
			{ name = "label", type = "string", doc = "Name shown in the progress panel" },
			{ name = "base", type = "number", min = 1, max = 10000, integer = true, doc = "Cost of tier 1" },
			{ name = "growth", type = "number", min = 0.01, max = 10, doc = "How fast the cost grows per tier" },
			{
				name = "mode",
				type = "string",
				oneOf = { "linear", "poly", "exp" },
				doc = "Curve family: linear adds, poly is a power, exp multiplies",
			},
			{ name = "maxTier", type = "number", min = 1, max = 20, integer = true, doc = "Highest tier" },
			{
				name = "effectPerTier",
				type = "number",
				min = 0,
				max = 100,
				doc = "Wrench: damage per tier. DroneShield: shield charges at each drill start per tier",
			},
		},
	},
	{
		name = "prestige",
		rowType = "PrestigeRow",
		doc = "The Rebuild loop (m16): reset upgrades for a lasting coin bonus and a marker",
		requiredIds = { "Rebuild" },
		fields = {
			ID,
			{ name = "label", type = "string", doc = "Button text" },
			{
				name = "requiredTier",
				type = "number",
				min = 1,
				max = 20,
				integer = true,
				doc = "Wrench tier needed to rebuild",
			},
			{ name = "coinBonusPercent", type = "number", min = 0, max = 100, doc = "Extra pickup coins per rebuild" },
		},
	},
	{
		name = "quests",
		rowType = "QuestRow",
		doc = "The quest board pool (m16): the board draws three dailies and shows every weekly",
		requiredIds = {},
		fields = {
			ID,
			{ name = "label", type = "string", doc = "What the board says" },
			{ name = "kind", type = "string", oneOf = { "daily", "weekly" }, doc = "Resets every UTC day or week" },
			{
				name = "event",
				type = "string",
				oneOf = { "coin", "drill_survived", "crawler_down", "drone_down", "purchase", "repair", "upgrade" },
				doc = "The game event that counts towards it",
			},
			{ name = "target", type = "number", min = 1, max = 1000, integer = true, doc = "Count needed" },
			{ name = "reward", type = "number", min = 0, max = 10000, integer = true, doc = "Coins paid on claim" },
		},
		check = function(rows: { Row }): { string }
			local daily, weekly = 0, 0
			for _, row in rows do
				if row.kind == "daily" then
					daily += 1
				elseif row.kind == "weekly" then
					weekly += 1
				end
			end
			local problems = {}
			if daily < 3 then
				table.insert(problems, "quests: the board needs at least 3 daily quests")
			end
			if weekly < 1 then
				table.insert(problems, "quests: the board needs at least 1 weekly quest")
			end
			return problems
		end,
	},
	{
		name = "economy",
		rowType = "ArchetypeRow",
		doc = "Player types for the 30-day economy simulation (m16) and the bands each must stay in",
		requiredIds = { "Casual", "Regular", "Grinder" },
		fields = {
			ID,
			{ name = "drills", type = "number", min = 0, max = 200, doc = "Drills played per day" },
			{ name = "padsPerDrill", type = "number", min = 0, max = 100, doc = "Coin pickups per drill" },
			{ name = "crawlersPerDrill", type = "number", min = 0, max = 50, doc = "Crawlers knocked out per drill" },
			{ name = "shieldsPerDay", type = "number", min = 0, max = 50, doc = "Shields bought per day" },
			{ name = "minBalance", type = "number", min = 0, doc = "Lowest healthy balance after 30 days" },
			{ name = "maxBalance", type = "number", min = 0, doc = "Highest healthy balance after 30 days" },
			{ name = "minSinkRatio", type = "number", min = 0, max = 1, doc = "Least share of earnings spent" },
			{
				name = "maxUpkeepShare",
				type = "number",
				min = 0,
				max = 1,
				doc = "Most share of earnings spent on upkeep",
			},
		},
	},
	{
		name = "season",
		rowType = "SeasonBeatRow",
		doc = "The live season's beats (m17); SeasonService runs them, Experience Configs can stop or force one",
		requiredIds = {},
		fields = {
			ID,
			{ name = "label", type = "string", doc = "Banner text while the beat runs" },
			{
				name = "kind",
				type = "string",
				oneOf = { "scrap_rush", "repair_week" },
				doc = "scrap_rush multiplies pickups; repair_week multiplies the beacon repair reward",
			},
			{ name = "starts", type = "string", doc = "UTC start, like 2026-12-04T18:00Z" },
			{ name = "ends", type = "string", doc = "UTC end, like 2026-12-06T18:00Z" },
			{ name = "multiplier", type = "number", min = 1, max = 5, doc = "How many times the beat pays" },
			{ name = "enabled", type = "boolean", doc = "false keeps the row but never runs it" },
			{
				name = "season",
				type = "string",
				optional = true,
				doc = "Season id like s01 or s02; a row without one belongs to s01",
			},
		},
		check = function(rows: { Row }): { string }
			return SeasonPlan.problems((rows :: unknown) :: { SeasonPlan.BeatRow })
		end,
	},
	{
		name = "experiments",
		rowType = "ExperimentRow",
		doc = "Per-player experiments (m17): each needs a clean window with no season beat, 14 to 60 days",
		requiredIds = {},
		fields = {
			ID,
			{ name = "flag", type = "string", doc = "The LiveFlags key whose arms the experiment compares" },
			{ name = "starts", type = "string", doc = "UTC start, like 2026-11-19T00:00Z" },
			{ name = "ends", type = "string", doc = "UTC end, like 2026-12-04T00:00Z" },
		},
		check = function(rows: { Row }): { string }
			return SeasonPlan.experimentProblems((rows :: unknown) :: { SeasonPlan.ExperimentRow })
		end,
	},
	{
		name = "seasonTrack",
		rowType = "SeasonTierRow",
		doc = "Season 1's tier track (m17): XP from play unlocks each tier and pays its reward once",
		requiredIds = { "1" },
		fields = {
			ID,
			{ name = "label", type = "string", doc = "Tier name shown to the player" },
			{ name = "xp", type = "number", min = 1, max = 1000000, integer = true, doc = "Season XP needed" },
			{ name = "reward", type = "number", min = 0, max = 1000, integer = true, doc = "Coins paid on unlock" },
		},
		-- Tiers are numbered in order and each needs more XP than the last.
		check = function(rows: { Row }): { string }
			local problems = {}
			local last = 0
			for index, row in rows do
				if row.id ~= tostring(index) then
					table.insert(problems, string.format("seasonTrack[%d].id: must be %d", index, index))
				end
				local xp = row.xp :: number
				if xp <= last then
					table.insert(
						problems,
						string.format("seasonTrack[%d].xp: must be more than the tier before", index)
					)
				end
				last = xp
			end
			return problems
		end,
	},
} :: { FileSchema }

-- Files that ContentRules checks, so validateAll leaves them alone.
local RULES_FILES: { [string]: boolean } = { items = true, enemies = true }

local function fileSchema(name: string): FileSchema?
	for _, schema in ContentSchema.FILES do
		if schema.name == name then
			return schema
		end
	end
	return nil
end

local function isFinite(value: unknown): boolean
	return typeof(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function checkField(field: Field, value: unknown, where: string, errors: { string })
	local at = where .. "." .. field.name
	if value == nil then
		if not field.optional then
			table.insert(errors, at .. ": missing")
		end
		return
	end
	if field.type == "string" then
		if typeof(value) ~= "string" or value == "" then
			table.insert(errors, at .. ": must be a non-empty string")
			return
		end
		local oneOf = field.oneOf
		if oneOf ~= nil and table.find(oneOf, value) == nil then
			table.insert(errors, at .. ": must be one of " .. table.concat(oneOf, ", "))
		end
	elseif field.type == "boolean" then
		if typeof(value) ~= "boolean" then
			table.insert(errors, at .. ": must be true or false")
		end
	elseif field.type == "number" then
		if not isFinite(value) then
			table.insert(errors, at .. ": must be a number")
			return
		end
		local number = value :: number
		if field.integer and number ~= math.floor(number) then
			table.insert(errors, at .. ": must be a whole number")
		end
		if field.min ~= nil and number < field.min then
			table.insert(errors, string.format("%s: must be at least %g", at, field.min))
		end
		if field.max ~= nil and number > field.max then
			table.insert(errors, string.format("%s: must be at most %g", at, field.max))
		end
	elseif field.type == "vec3" then
		local list = if typeof(value) == "table" then value :: { unknown } else nil
		if list == nil or #list ~= 3 or not isFinite(list[1]) or not isFinite(list[2]) or not isFinite(list[3]) then
			table.insert(errors, at .. ": must be three numbers [x, y, z]")
			return
		end
		if field.positive then
			for _, component in list do
				if (component :: number) <= 0 then
					table.insert(errors, at .. ": every component must be above 0")
					break
				end
			end
		end
	end
end

-- Every problem in one file, as "file[row].field: reason" lines. An
-- empty list means the file is valid.
function ContentSchema.validate(name: string, data: unknown): { string }
	local errors = {}
	local schema = fileSchema(name)
	if schema == nil then
		return { name .. ": no schema for this file" }
	end
	if typeof(data) ~= "table" then
		return { name .. ": must be a list of rows" }
	end
	local rows = data :: { unknown }
	local seen: { [string]: boolean } = {}
	local known: { [string]: boolean } = {}
	for _, field in schema.fields do
		known[field.name] = true
	end
	for index, raw in rows do
		local where = string.format("%s[%d]", name, index)
		if typeof(raw) ~= "table" then
			table.insert(errors, where .. ": must be an object")
			continue
		end
		local row = raw :: { [string]: unknown }
		for key in row do
			if not known[key] then
				table.insert(errors, where .. ": unknown field " .. tostring(key))
			end
		end
		for _, field in schema.fields do
			checkField(field, row[field.name], where, errors)
		end
		local id = row.id
		if typeof(id) == "string" then
			if seen[id] then
				table.insert(errors, where .. ".id: " .. id .. " is used twice")
			end
			seen[id] = true
		end
	end
	for _, id in schema.requiredIds do
		if not seen[id] then
			table.insert(errors, name .. ": the game needs a row with id " .. id)
		end
	end
	local check = schema.check
	if check ~= nil and #errors == 0 then
		for _, problem in check(rows :: { Row }) do
			table.insert(errors, problem)
		end
	end
	return errors
end

-- Checks every file the schema knows. files maps a file name (no
-- extension) to its decoded JSON; a missing file is an error.
function ContentSchema.validateAll(files: { [string]: unknown }): { string }
	local errors = {}
	for _, schema in ContentSchema.FILES do
		for _, problem in ContentSchema.validate(schema.name, files[schema.name]) do
			table.insert(errors, problem)
		end
	end
	-- Rules between two files: no enabled beat inside an experiment, and a
	-- season long enough to hold one. Only when each file is valid alone.
	if
		#ContentSchema.validate("season", files.season) == 0
		and #ContentSchema.validate("experiments", files.experiments) == 0
	then
		for _, problem in
			SeasonPlan.crossProblems(
				(files.season :: unknown) :: { SeasonPlan.BeatRow },
				(files.experiments :: unknown) :: { SeasonPlan.ExperimentRow }
			)
		do
			table.insert(errors, problem)
		end
	end
	for name in files do
		if fileSchema(name) == nil and not RULES_FILES[name] then
			table.insert(errors, name .. ": no schema for this file")
		end
	end
	table.sort(errors)
	return errors
end

local LUAU_TYPES: { [FieldType]: string } = {
	string = "string",
	number = "number",
	boolean = "boolean",
	vec3 = "{ number }",
}

-- The row types of the two files ContentRules checks. itemIdType is the
-- line ContentRules.itemIdType wrote from items.json.
local RULES_TYPES = {
	"-- items.json: What the quartermaster sells. Robux items carry a productKey, not a price",
	"export type ItemRow = {",
	"	id: ItemId,",
	"	-- upgrade is kept, consumable is used up, upkeep and rebuild are charged by the game",
	'	kind: "upgrade" | "consumable" | "upkeep" | "rebuild" | "pass" | "pack",',
	'	currency: "Coins" | "Robux",',
	"	-- Price in coins; left out for Robux items",
	"	price: number?,",
	"	-- The key in Ids.luau that names the Robux product; left out for coin items",
	"	productKey: string?,",
	"	-- A key in src/locale/Strings.csv",
	"	labelKey: string,",
	"}",
	"",
	"-- enemies.json: Enemy stats; distances are studs, times are seconds",
	"export type EnemyRow = {",
	"	id: string,",
	"	-- Health when it spawns",
	"	maxHealth: number,",
	"	-- Damage per touch or bite",
	"	damage: number,",
	"	-- Studs per second",
	"	speed: number,",
	"	-- Seconds between hits on one player",
	"	hitCooldown: number,",
	"	-- Coins for a kill",
	"	bounty: number,",
	"}",
	"",
}

-- The text of GeneratedTypes.luau. itemIdType is ContentRules.itemIdType
-- of the items. `lune run scripts/check-data` fails when the file on disk
-- differs.
function ContentSchema.generateTypes(itemIdType: string): string
	local lines = {
		"--!strict",
		"",
		"-- Generated by `lune run scripts/check-data --write` from the files in",
		"-- src/shared/data (ContentSchema.luau and ContentRules.luau).",
		"-- Do not edit: change the data or the schema and run the command again.",
		"",
		"-- Every item id in items.json, so a misspelt id is a type error.",
		itemIdType,
		"",
	}
	for _, line in RULES_TYPES do
		table.insert(lines, line)
	end
	for _, schema in ContentSchema.FILES do
		table.insert(lines, "-- " .. schema.name .. ".json: " .. schema.doc)
		table.insert(lines, "export type " .. schema.rowType .. " = {")
		for _, field in schema.fields do
			local luauType = LUAU_TYPES[field.type]
			local oneOf = field.oneOf
			if oneOf ~= nil then
				local quoted = {}
				for _, option in oneOf do
					table.insert(quoted, string.format("%q", option))
				end
				luauType = table.concat(quoted, " | ")
			end
			if field.optional then
				-- A union needs its parentheses; a single type does not (stylua agrees).
				luauType = if oneOf ~= nil then "(" .. luauType .. ")?" else luauType .. "?"
			end
			table.insert(lines, string.format("\t-- %s", field.doc))
			table.insert(lines, string.format("\t%s: %s,", field.name, luauType))
		end
		table.insert(lines, "}")
		table.insert(lines, "")
	end
	table.insert(lines, "export type ContentFiles = {")
	table.insert(lines, "	items: { ItemRow },")
	table.insert(lines, "	enemies: { EnemyRow },")
	for _, schema in ContentSchema.FILES do
		table.insert(lines, string.format("\t%s: { %s },", schema.name, schema.rowType))
	end
	table.insert(lines, "}")
	table.insert(lines, "")
	table.insert(lines, "return {}")
	table.insert(lines, "")
	return table.concat(lines, "\n")
end

return ContentSchema
