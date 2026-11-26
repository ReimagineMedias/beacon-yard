# Architecture at scale level 3: a loader that orders services and refuses cycles

Starts from `m14-ship`.

The check is `challenges/architecture-at-scale.luau`. It is not part of the default suite. It boots fake modules, so it needs no map, no players and no change to `src/`. Edit `challenges/work/service_loader.luau`, not the test.

It checks the rules a loader needs before it can replace the hand-ordered start calls in `src/server/init.server.luau`: dependencies first, the same order whatever order the list is in, a clear error for an unknown dependency or a cycle, roots that pull in only what they need, and a boot that runs every `init` before any `start` and hands each `start` exactly the modules it declared.

## Solution

`work/service_loader.luau`

```lua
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
```

`order` is Kahn's algorithm with one rule added: of all the services whose dependencies have started, take the one whose name sorts first, then look again. That makes the order depend only on the names and their deps, so a teammate who adds a service at the top of the list cannot change when the others start. When nothing is ready but services are left, every one of them is waiting on another one that is left, so there is a loop. `findCycle` walks from the first stuck name through stuck deps until a name repeats and reports only that loop, so the message points at the two or three services to fix instead of every bystander.

`boot` refuses to call anything when `order` fails. A half-booted server with some services started and others not is harder to debug than one that stops with "cycle: DroneService -> RoundService -> DroneService". All inits run before any start, so an init that only builds its own state (the wrench in `StarterPack`, the remotes folder) is done before anything can yield. Passing each `start` a table of its declared deps is dependency injection: a test hands `CoinService` a fake `DataService` the same way.

Passes: `order_deps_first`, `order_ignores_input_order`, `order_ties_by_name`, `order_takes_first_ready`, `cycle_rejected`, `cycle_message_skips_bystanders`, `self_cycle_rejected`, `unknown_dep_rejected`, `roots_pull_in_deps`, `boot_inits_then_starts`, `boot_injects_deps`, `boot_refuses_cycle`.
