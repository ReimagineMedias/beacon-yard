--!nocheck
-- A pretend DataModel for Lune, so the game's pure modules and the Jest
-- specs run on a laptop or a CI runner without Roblox. It maps the same
-- folders as test.project.json:
--
--   ReplicatedStorage.Shared      src/shared
--   ReplicatedStorage.UnitTests   unit/specs
--   ServerStorage.Server          src/server
--
-- A folder is a fake Instance, a .luau or .json file is a fake
-- ModuleScript, and require() of one loads the file with `script`, `game`
-- and the Roblox datatypes Lune ships (Vector3, CFrame, Color3, Enum...).
-- Any other service is a stub that accepts every call, so a module that
-- only touches a service inside its functions still loads. A module that
-- really needs the engine fails its spec, which is the honest result.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local task = require("@lune/task")

local DataModel = {}

local stub
stub = setmetatable({}, {
	__index = function()
		return stub
	end,
	__call = function()
		return stub
	end,
	__tostring = function()
		return "stub"
	end,
})

local cache = {}
local instances = {}

local makeInstance
local requireInstance

-- Rojo's file naming: X.luau becomes the module X, X.server.luau and
-- X.client.luau are scripts (skipped here), X.json is a module that
-- returns the decoded table, and a folder with init.luau is a module named
-- after the folder. Lune's file calls yield, and a metamethod may not
-- yield, so a folder reads its whole subtree when it is made.
local function scan(dir: string): { [string]: { path: string, kind: string } }
	local entries = {}
	if not fs.isDir(dir) then
		return entries
	end
	for _, entry in fs.readDir(dir) do
		local full = dir .. "/" .. entry
		if fs.isDir(full) then
			entries[entry] = {
				path = full,
				kind = if fs.isFile(full .. "/init.luau") then "ModuleScriptFolder" else "Folder",
			}
		else
			local name = string.match(entry, "^(.-)%.luau$") or string.match(entry, "^(.-)%.json$")
			if
				name
				and name ~= "init"
				and not string.find(name, "%.server$")
				and not string.find(name, "%.client$")
			then
				entries[name] = { path = full, kind = "ModuleScript" }
			end
		end
	end
	return entries
end

function makeInstance(path: string, kind: string, name: string, parent, mounts)
	local key = path .. "|" .. name
	if instances[key] then
		return instances[key]
	end
	local self = { __path = path, __kind = kind, __mounts = mounts or {} }
	local children = {}
	local methods = {}
	local function find(childName: string)
		return rawget(self, "__mounts")[childName] or children[childName]
	end
	function methods.FindFirstChild(_, childName: string)
		return find(childName)
	end
	function methods.WaitForChild(_, childName: string)
		local found = find(childName)
		if found == nil then
			error(string.format("%s.%s does not exist (%s)", name, childName, path), 2)
		end
		return found
	end
	function methods.IsA(_, className: string)
		if className == "ModuleScript" or className == "LuaSourceContainer" then
			return kind == "ModuleScript" or kind == "ModuleScriptFolder"
		end
		if className == "Folder" then
			return kind == "Folder"
		end
		return className == "Instance"
	end
	function methods.GetChildren()
		local list = {}
		for _, mounted in rawget(self, "__mounts") do
			table.insert(list, mounted)
		end
		for _, child in children do
			table.insert(list, child)
		end
		return list
	end
	function methods.GetFullName()
		return path
	end
	setmetatable(self, {
		__index = function(_, field)
			if field == "Name" then
				return name
			elseif field == "Parent" then
				return parent
			elseif field == "ClassName" then
				return if kind == "Folder" then "Folder" else "ModuleScript"
			elseif methods[field] then
				return methods[field]
			end
			local child = find(field)
			if child == nil then
				error(string.format("%s is not a valid member of %s", tostring(field), name), 2)
			end
			return child
		end,
		__tostring = function()
			return name
		end,
	})
	instances[key] = self
	if kind == "Folder" or kind == "ModuleScriptFolder" then
		for childName, entry in scan(path) do
			children[childName] = makeInstance(entry.path, entry.kind, childName, self, nil)
		end
	end
	return self
end

local services = {}
local root = "."

local function service(name: string)
	return services[name] or stub
end

local game = setmetatable({}, {
	__index = function(_, field)
		if field == "GetService" or field == "FindService" then
			return function(_, serviceName: string)
				return service(serviceName)
			end
		end
		return service(field)
	end,
})

local function environment(script)
	return {
		game = game,
		workspace = stub,
		script = script,
		require = function(target)
			return requireInstance(target)
		end,
		task = task,
		typeof = roblox.typeof or typeof,
		Vector3 = roblox.Vector3,
		Vector2 = roblox.Vector2,
		CFrame = roblox.CFrame,
		Color3 = roblox.Color3,
		UDim = roblox.UDim,
		UDim2 = roblox.UDim2,
		Enum = roblox.Enum,
		NumberRange = roblox.NumberRange,
		TweenInfo = stub,
		Instance = roblox.Instance,
		RaycastParams = stub,
	}
end

function requireInstance(target)
	if type(target) ~= "table" or rawget(target, "__path") == nil then
		error("Lune DataModel: require() takes a fake ModuleScript, got " .. tostring(target), 2)
	end
	local path = rawget(target, "__path")
	if rawget(target, "__kind") == "ModuleScriptFolder" then
		path = path .. "/init.luau"
	elseif rawget(target, "__kind") ~= "ModuleScript" then
		error("Lune DataModel: " .. tostring(target) .. " is a folder, not a module", 2)
	end
	if cache[path] ~= nil then
		return cache[path]
	end
	if rawget(target, "__value") ~= nil then
		cache[path] = rawget(target, "__value")
		return rawget(target, "__value")
	end
	local source = fs.readFile(path)
	local result
	if string.sub(path, -5) == ".json" then
		result = serde.decode("json", source)
	else
		local chunk = luau.load(source, { debugName = path, environment = environment(target) })
		result = chunk()
	end
	cache[path] = result
	return result
end

-- Builds the services. `repo` is the repository root, `extra` lets a
-- caller mount fake modules (the Jest shim) at a service path.
function DataModel.mount(repo: string, extra: { [string]: { [string]: unknown } }?)
	root = repo
	local replicated = makeInstance(root .. "/.lune-none", "Folder", "ReplicatedStorage", game, {})
	rawget(replicated, "__mounts").Shared = makeInstance(root .. "/src/shared", "Folder", "Shared", replicated, nil)
	rawget(replicated, "__mounts").UnitTests =
		makeInstance(root .. "/unit/specs", "Folder", "UnitTests", replicated, nil)
	local serverStorage = makeInstance(root .. "/.lune-none-server", "Folder", "ServerStorage", game, {})
	rawget(serverStorage, "__mounts").Server =
		makeInstance(root .. "/src/server", "Folder", "Server", serverStorage, nil)
	services.ReplicatedStorage = replicated
	services.ServerStorage = serverStorage
	for serviceName, children in extra or {} do
		local holder = services[serviceName]
		for childName, value in children do
			local fake = makeInstance(root .. "/.lune-mount/" .. childName, "ModuleScript", childName, holder, nil)
			fake.__value = value
			rawget(holder, "__mounts")[childName] = fake
		end
	end
	return game
end

-- Loads one file as a module with `script` pointing at it.
function DataModel.requirePath(path: string, name: string)
	local folder = string.match(path, "^(.*)/[^/]+$") or "."
	local parent = makeInstance(folder, "Folder", string.match(folder, "([^/]+)$") or folder, nil, nil)
	return requireInstance(makeInstance(path, "ModuleScript", name, parent, nil))
end

-- A fake folder at path whose named children are replaced by `mounts`
-- (name -> fake instance), for running a file against other modules.
function DataModel.folder(path: string, name: string, mounts: { [string]: unknown })
	return makeInstance(path, "Folder", name, nil, mounts)
end

-- A fake ModuleScript for one file, optionally under a fake parent.
function DataModel.module(path: string, name: string, parent: unknown?)
	return makeInstance(path, "ModuleScript", name, parent, nil)
end

-- Loads a fake ModuleScript with require semantics (cached).
function DataModel.require(instance)
	return requireInstance(instance)
end

function DataModel.shared(name: string)
	return requireInstance(services.ReplicatedStorage.Shared:WaitForChild(name))
end

function DataModel.server(name: string)
	return requireInstance(services.ServerStorage.Server:WaitForChild(name))
end

function DataModel.reset()
	table.clear(cache)
end

return DataModel
