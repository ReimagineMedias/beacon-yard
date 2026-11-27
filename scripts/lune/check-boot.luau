--!nocheck
-- Checks the server boot graph without booting anything. It reads the
-- `Service.deps = { ... }` line of every module in src/server from source
-- (the way scripts/check-requires.mjs reads requires), reads each role's
-- root services from the ROLES table in init.server.luau, and orders every
-- role with the real Loader. Exits 1 on an unknown dependency, a cycle, or
-- a root that is not a service, with the loop named, so CI fails before
-- anyone presses Play.
--
-- Usage (from the repo root): lune run scripts/lune/check-boot

local fs = require("@lune/fs")
local process = require("@lune/process")

local Loader = require("../../src/server/Loader")

local SERVER = "src/server"

-- Names inside one brace list: "A", "B".
local function names(list: string): { string }
	local found = {}
	for name in string.gmatch(list, '"(%w+)"') do
		table.insert(found, name)
	end
	return found
end

local specs = {}
for _, entry in fs.readDir(SERVER) do
	local name = string.match(entry, "^(%w+)%.luau$")
	if name then
		local source = fs.readFile(SERVER .. "/" .. entry)
		local list = string.match(source, "\n" .. name .. "%.deps%s*=%s*{([^}]*)}")
		if list then
			table.insert(specs, { name = name, deps = names(list) })
		end
	end
end

-- ROLES = { Lobby = { ... }, Solo = { ... } } plus the table.insert lines
-- that add to a role after it (Match is Solo plus MatchService).
local init = fs.readFile(SERVER .. "/init.server.luau")
local table_ = string.match(init, "local ROLES[^=]*=%s*(%b{})")
local roles = {}
if table_ then
	for role, list in string.gmatch(table_, "(%w+)%s*=%s*(%b{})") do
		roles[role] = names(list)
	end
end
for role, extra in string.gmatch(init, "ROLES%.(%w+) = table%.clone%(ROLES%.(%w+)%)") do
	roles[role] = table.clone(roles[extra] or {})
end
for role, name in string.gmatch(init, 'table%.insert%(ROLES%.(%w+), "(%w+)"%)') do
	table.insert(roles[role], name)
end

local problems = {}
if #specs == 0 or next(roles) == nil then
	table.insert(problems, "found no services or no roles; did the deps or ROLES layout change?")
end
local roleNames = {}
for role in roles do
	table.insert(roleNames, role)
end
table.sort(roleNames)
for _, role in roleNames do
	local order, err = Loader.order(specs, roles[role])
	if order == nil then
		table.insert(problems, role .. ": " .. tostring(err))
	else
		print(string.format("check-boot: %s boots %d services", role, #order))
	end
end

for _, problem in problems do
	print("check-boot: " .. problem)
end
if #problems > 0 then
	process.exit(1)
end
print(string.format("check-boot: %d services, %d roles, no unknown dependency and no cycle", #specs, #roleNames))
