--!nocheck
-- Checks the content files designers edit (src/shared/data/*.json) and
-- keeps src/shared/GeneratedTypes.luau in step with them. Exits 1 with
-- one line per problem, so CI fails on a broken row before anyone presses
-- Play.
--   items.json and enemies.json: ContentRules (shape and design rules),
--     with the label keys of src/locale/Strings.csv and the wrench damage
--     from src/shared/Config.luau.
--   every other file: ContentSchema, the same rules the game checks at boot.
--   GeneratedTypes.luau: must match what the data and the schema generate.
--
-- Usage (from the repo root):
--   lune run scripts/check-data            check everything
--   lune run scripts/check-data --write    also rewrite GeneratedTypes.luau

local fs = require("@lune/fs")
local process = require("@lune/process")

local Content = require("./lune/lib/content")
local ContentRules = require("../src/shared/ContentRules")

local STRINGS = "src/locale/Strings.csv"
local CONFIG = "src/shared/Config.luau"

local write = table.find(process.args, "--write") ~= nil

local schema = Content.schema()
local files, problems = Content.read()

-- The first column of Strings.csv: every key a labelKey may name.
local strings = {}
for line in string.gmatch(fs.readFile(STRINGS), "[^\r\n]+") do
	local key = string.match(line, "^([^,]+),")
	if key ~= nil and key ~= "Key" then
		strings[key] = true
	end
end

local wrench = tonumber(string.match(fs.readFile(CONFIG), "WRENCH_DAMAGE = (%d+)"))
if wrench == nil then
	table.insert(problems, CONFIG .. ": could not read WRENCH_DAMAGE")
	wrench = 1
end

local items = if type(files.items) == "table" then files.items.items else nil
local enemies = if type(files.enemies) == "table" then files.enemies.enemies else nil
if type(items) ~= "table" then
	table.insert(problems, 'items.json: must be an object like { "items": [ ... ] }')
end
if type(enemies) ~= "table" then
	table.insert(problems, 'enemies.json: must be an object like { "enemies": [ ... ] }')
end

if type(items) == "table" and type(enemies) == "table" then
	for _, problem in ContentRules.validate({ items = items, enemies = enemies }, strings, wrench) do
		table.insert(problems, problem)
	end
	local expected = schema.generateTypes(ContentRules.itemIdType(items))
	local current = if fs.isFile(Content.TYPES) then string.gsub(fs.readFile(Content.TYPES), "\r\n", "\n") else ""
	if write then
		if current ~= expected then
			fs.writeFile(Content.TYPES, expected)
			print("check-data: wrote " .. Content.TYPES)
		end
	elseif current ~= expected then
		table.insert(problems, Content.TYPES .. " is out of date: run lune run scripts/check-data --write")
	end
end

for _, problem in schema.validateAll(files) do
	table.insert(problems, problem)
end

for _, problem in problems do
	print("check-data: " .. problem)
end
if #problems > 0 then
	process.exit(1)
end
local count = 0
for _ in files do
	count += 1
end
print(string.format("check-data: %d content files are valid", count))
