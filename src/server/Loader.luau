--!strict

-- The finished service loader, used by src/server/init.server.luau. It
-- replaces the hand-ordered start calls. Each service module lists the
-- names it needs in `deps`; the loader works out the order, boots a role
-- from a short list of root services, and refuses to boot when a
-- dependency is unknown or two services wait on each other.
--
--   order(specs, roots): the service names so that each one comes after
--   all of its deps. Of the services ready at the same time, the one
--   whose name sorts first goes first, so the result never depends on the
--   order of specs. With roots, only the roots and what they need.
--   On a problem it returns nil and a message:
--     "unknown dependency: <service> needs <dep>";
--     "cycle: A -> B -> A", naming only the services in the loop.
--   boot(specs, modules, roots): calls init() on every module in order,
--   then start(deps) on every module in order, where deps holds the
--   modules that service declared, by name. An init must not yield. A
--   start may. On an error it returns false and the message, and calls
--   nothing.
--
-- This module is pure: no Roblox services, so the specs run it anywhere.

export type ServiceSpec = {
	name: string,
	deps: { string },
}

export type Module = {
	init: (() -> ())?,
	start: ((deps: { [string]: Module }) -> ())?,
}

local Loader = {}

local function byName(specs: { ServiceSpec }): { [string]: ServiceSpec }
	local map = {}
	for _, spec in specs do
		map[spec.name] = spec
	end
	return map
end

-- Every name in roots plus everything they need, or every spec when roots is nil.
local function wanted(map: { [string]: ServiceSpec }, roots: { string }?): ({ [string]: boolean }?, string?)
	local keep: { [string]: boolean } = {}
	if roots == nil then
		for name in map do
			keep[name] = true
		end
		return keep, nil
	end
	local stack = table.clone(roots)
	while #stack > 0 do
		local name = table.remove(stack) :: string
		if not keep[name] then
			local spec = map[name]
			if spec == nil then
				return nil, "unknown service: " .. name
			end
			keep[name] = true
			for _, dep in spec.deps do
				table.insert(stack, dep)
			end
		end
	end
	return keep, nil
end

-- Follows unfinished deps from a stuck service until a name repeats.
local function findCycle(map: { [string]: ServiceSpec }, left: { [string]: boolean }): string
	local names = {}
	for name in left do
		table.insert(names, name)
	end
	table.sort(names)
	local path = {}
	local seenAt: { [string]: number } = {}
	local current = names[1]
	while seenAt[current] == nil do
		table.insert(path, current)
		seenAt[current] = #path
		local nextName = nil
		local deps = table.clone(map[current].deps)
		table.sort(deps)
		for _, dep in deps do
			if left[dep] then
				nextName = dep
				break
			end
		end
		current = nextName :: string
	end
	local loop = {}
	for i = seenAt[current], #path do
		table.insert(loop, path[i])
	end
	table.insert(loop, current)
	return "cycle: " .. table.concat(loop, " -> ")
end

function Loader.order(specs: { ServiceSpec }, roots: { string }?): ({ string }?, string?)
	local map = byName(specs)
	for _, spec in specs do
		for _, dep in spec.deps do
			if map[dep] == nil then
				return nil, "unknown dependency: " .. spec.name .. " needs " .. dep
			end
		end
	end
	local keep, err = wanted(map, roots)
	if keep == nil then
		return nil, err
	end

	local left: { [string]: boolean } = {}
	local count = 0
	for name in keep do
		left[name] = true
		count += 1
	end
	local order = {}
	while #order < count do
		local ready = {}
		for name in left do
			local blocked = false
			for _, dep in map[name].deps do
				if left[dep] then
					blocked = true
					break
				end
			end
			if not blocked then
				table.insert(ready, name)
			end
		end
		if #ready == 0 then
			return nil, findCycle(map, left)
		end
		table.sort(ready)
		local pick = ready[1]
		left[pick] = nil
		table.insert(order, pick)
	end
	return order, nil
end

function Loader.boot(specs: { ServiceSpec }, modules: { [string]: Module }, roots: { string }?): (boolean, string?)
	local order, err = Loader.order(specs, roots)
	if order == nil then
		return false, err
	end
	local map = byName(specs)
	for _, name in order do
		local init = modules[name].init
		if init ~= nil then
			init()
		end
	end
	for _, name in order do
		local start = modules[name].start
		if start ~= nil then
			local deps: { [string]: Module } = {}
			for _, dep in map[name].deps do
				deps[dep] = modules[dep]
			end
			start(deps)
		end
	end
	return true, nil
end

return Loader
