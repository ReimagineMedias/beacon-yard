--!strict

-- The game's content, read from the JSON files in Shared/data. Rojo turns
-- each .json file into a ModuleScript that returns the decoded table, so
-- the files designers edit are what the game runs. items.json and
-- enemies.json are objects ({ "items": [...] }); the other files are
-- plain row lists. The row lists are checked against ContentSchema the
-- first time this module loads: a broken row stops the server with one
-- line per problem, instead of a nil price in the middle of a round.
-- Config checks items and enemies with ContentRules (it knows the wrench
-- damage). CI runs the same checks without Roblox
-- (`lune run scripts/check-data`).
--
-- Code reads rows by id through the functions below. Each returns a row
-- typed by GeneratedTypes.luau, so a typo in a field name is a type error.

local ContentSchema = require(script.Parent.ContentSchema)
local GeneratedTypes = require(script.Parent.GeneratedTypes)

type ItemRow = GeneratedTypes.ItemRow
type EnemyRow = GeneratedTypes.EnemyRow
type RewardRow = GeneratedTypes.RewardRow
type ZoneRow = GeneratedTypes.ZoneRow
type UpgradeRow = GeneratedTypes.UpgradeRow
type PrestigeRow = GeneratedTypes.PrestigeRow
type QuestRow = GeneratedTypes.QuestRow
type ArchetypeRow = GeneratedTypes.ArchetypeRow
type SeasonBeatRow = GeneratedTypes.SeasonBeatRow
type SeasonTierRow = GeneratedTypes.SeasonTierRow
type ExperimentRow = GeneratedTypes.ExperimentRow

local folder = script.Parent:WaitForChild("data")

local function load(name: string): unknown
	local module = folder:FindFirstChild(name)
	if module ~= nil and module:IsA("ModuleScript") then
		return (require :: (ModuleScript) -> unknown)(module)
	end
	return nil
end

local raw: { [string]: unknown } = {}
for _, schema in ContentSchema.FILES do
	raw[schema.name] = load(schema.name)
end

local problems = ContentSchema.validateAll(raw)
if #problems > 0 then
	error("[Content] data is not valid:\n  " .. table.concat(problems, "\n  "), 0)
end

-- validateAll checked every row, so the casts below are safe.
local itemsFile = load("items") :: { items: { ItemRow } }?
local enemiesFile = load("enemies") :: { enemies: { EnemyRow } }?
if itemsFile == nil or enemiesFile == nil then
	error("[Content] data needs items.json and enemies.json", 0)
end

local files: GeneratedTypes.ContentFiles = {
	items = itemsFile.items,
	enemies = enemiesFile.enemies,
	rewards = raw.rewards :: { RewardRow },
	zones = raw.zones :: { ZoneRow },
	upgrades = raw.upgrades :: { UpgradeRow },
	prestige = raw.prestige :: { PrestigeRow },
	quests = raw.quests :: { QuestRow },
	economy = raw.economy :: { ArchetypeRow },
	season = raw.season :: { SeasonBeatRow },
	seasonTrack = raw.seasonTrack :: { SeasonTierRow },
	experiments = raw.experiments :: { ExperimentRow },
}

local function byId<T>(rows: { T }, id: string, file: string): T
	for _, row in rows do
		if ((row :: unknown) :: { id: string }).id == id then
			return row
		end
	end
	error(string.format("[Content] %s has no row %s", file, id), 3)
end

local Content = {}

function Content.files(): GeneratedTypes.ContentFiles
	return files
end

function Content.item(id: GeneratedTypes.ItemId): ItemRow
	return byId(files.items, id, "items")
end

-- The item with this id, or nil. For input that has not been checked yet,
-- like the name a client sends with ShopBuy.
function Content.findItem(id: unknown): ItemRow?
	for _, row in files.items do
		if row.id == id then
			return row
		end
	end
	return nil
end

-- The coin price of a Coins item. A Robux item has no price in the data
-- (the Creator Hub owns it), so asking for one is a mistake.
function Content.price(id: GeneratedTypes.ItemId): number
	local price = Content.item(id).price
	if price == nil then
		error(string.format("[Content] item %s has no coin price", id), 2)
	end
	return price
end

function Content.enemy(id: string): EnemyRow
	return byId(files.enemies, id, "enemies")
end

function Content.reward(id: string): RewardRow
	return byId(files.rewards, id, "rewards")
end

function Content.zones(): { ZoneRow }
	return files.zones
end

function Content.upgrade(id: string): UpgradeRow
	return byId(files.upgrades, id, "upgrades")
end

function Content.prestige(id: string): PrestigeRow
	return byId(files.prestige, id, "prestige")
end

function Content.quests(): { QuestRow }
	return files.quests
end

return Content
