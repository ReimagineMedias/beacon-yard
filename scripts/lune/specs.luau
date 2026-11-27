--!nocheck
-- Runs the Jest specs in unit/specs with Lune, outside Roblox, in about a
-- second. Jest-Lua itself only runs inside Roblox (unit/run.server.luau,
-- or the luau-execution CI job); this runner gives the same specs a fast
-- local and CI pass. A spec whose module needs the engine fails here, so
-- keep pure logic in pure modules.
--
-- Usage (from the repo root): lune run scripts/lune/specs [name-filter]

local fs = require("@lune/fs")
local process = require("@lune/process")

local DataModel = require("./lib/datamodel")
local Jest = require("./lib/jest")

local filter = process.args[1]

-- Mount the Jest shim where the specs look for Jest-Lua.
local game = DataModel.mount(".", {})
local replicated = game:GetService("ReplicatedStorage")
local devPackages = {
	__path = "./.lune-mount/DevPackages",
	__kind = "Folder",
}
setmetatable(devPackages, {
	__index = function(_, field)
		if field == "JestGlobals" then
			return { __path = "./.lune-mount/JestGlobals", __kind = "ModuleScript", __value = Jest }
		end
		error(tostring(field) .. " is not a DevPackage in the Lune shim")
	end,
})
rawget(replicated, "__mounts").DevPackages = devPackages

local files = {}
for _, entry in fs.readDir("unit/specs") do
	if string.match(entry, "%.spec%.luau$") and (filter == nil or string.find(entry, filter, 1, true)) then
		table.insert(files, entry)
	end
end
table.sort(files)

local loadFailures = {}
for _, entry in files do
	local name = string.gsub(entry, "%.luau$", "")
	DataModel.reset()
	local ok, err = pcall(DataModel.requirePath, "unit/specs/" .. entry, name)
	if not ok then
		table.insert(loadFailures, entry .. ": " .. tostring(err))
	end
end

local results = Jest.results()
for _, failure in results.failures do
	print("FAIL " .. failure)
end
for _, failure in loadFailures do
	print("ERROR " .. failure)
end
print(
	string.format(
		"lune specs: %d passed, %d failed, %d spec files, %d did not load",
		results.passed,
		results.failed,
		#files,
		#loadFailures
	)
)
if results.failed > 0 or #loadFailures > 0 then
	process.exit(1)
end
