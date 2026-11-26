--!strict

-- Starts from m14-ship.
-- Level 3 check for the Architecture at scale lesson: the pure rules of a
-- service loader. It boots fake modules, so it needs no place, no map and
-- no players.
-- Not part of the default suite. Run it with
-- RunGameTests:Invoke("architecture-at-scale") (see challenges/README.md).
-- It reads only work/service_loader.luau.

type ServiceSpec = {
	name: string,
	deps: { string },
}

type Module = {
	init: (() -> ())?,
	start: ((deps: { [string]: Module }) -> ())?,
}

local Loader = require(script.Parent:WaitForChild("work"):WaitForChild("service_loader")) :: {
	order: (specs: { ServiceSpec }, roots: { string }?) -> ({ string }?, string?),
	boot: (specs: { ServiceSpec }, modules: { [string]: Module }, roots: { string }?) -> (boolean, string?),
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local function expect(ctx: ChallengeCtx?, name: string, ok: boolean, reason: string)
	if ctx ~= nil and ctx.expect ~= nil then
		ctx.expect(name, ok, reason)
		return
	end
	if ok then
		print("TEST PASS " .. name)
	else
		print("TEST FAIL " .. name .. ": " .. reason)
	end
end

-- The yard's real server modules and the modules each one requires at
-- m14-ship (CombatService and ShopService through their childModule helper).
local YARD: { ServiceSpec } = {
	{ name = "Remotes", deps = {} },
	{ name = "DataMigration", deps = {} },
	{ name = "DataService", deps = { "DataMigration", "Remotes" } },
	{ name = "Analytics", deps = { "DataService" } },
	{ name = "FlagService", deps = { "Remotes" } },
	{ name = "CoinService", deps = { "Analytics", "DataService", "FlagService", "Remotes" } },
	{ name = "PassService", deps = { "DataService", "Remotes" } },
	{ name = "ReceiptRules", deps = {} },
	{ name = "MonetizationService", deps = { "ReceiptRules", "Remotes" } },
	{ name = "ShopService", deps = { "Analytics", "DataService", "MonetizationService", "PassService", "Remotes" } },
	{ name = "SettingsService", deps = { "Remotes" } },
	{ name = "WorldLook", deps = {} },
}

local function shuffled(list: { ServiceSpec }, seed: number): { ServiceSpec }
	local copy = table.clone(list)
	local state = seed
	for i = #copy, 2, -1 do
		-- The ZX81 generator: small constants, so the id guard stays quiet.
		state = (state * 75 + 74) % 65537
		local j = state % i + 1
		copy[i], copy[j] = copy[j], copy[i]
	end
	return copy
end

local function indexOf(list: { string }, name: string): number
	return table.find(list, name) or 0
end

local function depsFirst(order: { string }, specs: { ServiceSpec }): (boolean, string)
	for _, spec in specs do
		for _, dep in spec.deps do
			if indexOf(order, dep) == 0 or indexOf(order, dep) > indexOf(order, spec.name) then
				return false, dep .. " must come before " .. spec.name
			end
		end
	end
	return true, ""
end

local function joined(list: { string }?): string
	return if list == nil then "nil" else table.concat(list, ", ")
end

local function run(ctx: ChallengeCtx?)
	local order, err = Loader.order(YARD)
	local okDeps, why = false, tostring(err)
	if order ~= nil then
		okDeps, why = depsFirst(order, YARD)
	end
	expect(
		ctx,
		"order_deps_first",
		order ~= nil and #order == #YARD and okDeps,
		"every dependency starts first: " .. why
	)

	local a = Loader.order(shuffled(YARD, 7))
	local b = Loader.order(shuffled(YARD, 99))
	expect(
		ctx,
		"order_ignores_input_order",
		joined(a) == joined(order) and joined(b) == joined(order),
		"two shuffled lists give the same order, got " .. joined(a) .. " / " .. joined(b)
	)

	local ties = Loader.order({
		{ name = "WorldLook", deps = {} },
		{ name = "AnnounceService", deps = {} },
		{ name = "PolicyProbe", deps = {} },
	})
	expect(
		ctx,
		"order_ties_by_name",
		joined(ties) == "AnnounceService, PolicyProbe, WorldLook",
		"services that are ready together go by name, got " .. joined(ties)
	)

	local pick = Loader.order({
		{ name = "Zed", deps = {} },
		{ name = "Alpha", deps = { "Zed" } },
		{ name = "Mid", deps = {} },
	})
	expect(
		ctx,
		"order_takes_first_ready",
		joined(pick) == "Mid, Zed, Alpha",
		"pick the first ready name each time, so Mid, Zed, Alpha; got " .. joined(pick)
	)

	local noCycle, cycleErr = Loader.order({
		{ name = "Remotes", deps = {} },
		{ name = "RoundService", deps = { "DroneService", "Remotes" } },
		{ name = "DroneService", deps = { "RoundService" } },
	})
	local message = cycleErr or ""
	expect(
		ctx,
		"cycle_rejected",
		noCycle == nil
			and string.sub(message, 1, 6) == "cycle:"
			and string.find(message, "RoundService", 1, true) ~= nil
			and string.find(message, "DroneService", 1, true) ~= nil,
		"a cycle returns nil and 'cycle: ...' naming both services, got " .. message
	)
	expect(
		ctx,
		"cycle_message_skips_bystanders",
		string.find(message, "Remotes", 1, true) == nil,
		"Remotes is not in the cycle, so the message leaves it out, got " .. message
	)

	local selfLoop, selfErr = Loader.order({ { name = "Analytics", deps = { "Analytics" } } })
	expect(
		ctx,
		"self_cycle_rejected",
		selfLoop == nil and string.sub(selfErr or "", 1, 6) == "cycle:",
		"a service that needs itself is a cycle, got " .. tostring(selfErr)
	)

	local missing, missingErr = Loader.order({ { name = "CoinService", deps = { "QuestService" } } })
	local missingMessage = missingErr or ""
	expect(
		ctx,
		"unknown_dep_rejected",
		missing == nil
			and string.find(missingMessage, "CoinService", 1, true) ~= nil
			and string.find(missingMessage, "QuestService", 1, true) ~= nil,
		"an unknown dependency returns nil and names both services, got " .. missingMessage
	)

	local lobby = Loader.order(YARD, { "PassService", "SettingsService" })
	expect(
		ctx,
		"roots_pull_in_deps",
		joined(lobby) == "DataMigration, Remotes, DataService, PassService, SettingsService",
		"roots boot themselves and what they need, nothing else, got " .. joined(lobby)
	)

	local calls: { string } = {}
	local received: { [string]: { string } } = {}
	local function fake(name: string): Module
		return {
			init = function()
				table.insert(calls, "init " .. name)
			end,
			start = function(deps: { [string]: Module })
				table.insert(calls, "start " .. name)
				local names = {}
				for depName in deps do
					table.insert(names, depName)
				end
				table.sort(names)
				received[name] = names
			end,
		}
	end
	local specs: { ServiceSpec } = {
		{ name = "Remotes", deps = {} },
		{ name = "DataService", deps = { "Remotes" } },
		{ name = "CoinService", deps = { "DataService", "Remotes" } },
	}
	local modules = { Remotes = fake("Remotes"), DataService = fake("DataService"), CoinService = fake("CoinService") }
	modules.Remotes.init = nil
	local booted = Loader.boot(specs, modules)
	expect(
		ctx,
		"boot_inits_then_starts",
		booted == true
			and table.concat(calls, ", ")
				== "init DataService, init CoinService, start Remotes, start DataService, start CoinService",
		"every init runs before any start, in order, skipping a missing init; got " .. table.concat(calls, ", ")
	)
	expect(
		ctx,
		"boot_injects_deps",
		joined(received.CoinService) == "DataService, Remotes" and joined(received.Remotes) == "",
		"start gets a table of exactly its declared deps, got " .. joined(received.CoinService)
	)

	table.clear(calls)
	local refused = Loader.boot({
		{ name = "Remotes", deps = { "DataService" } },
		{ name = "DataService", deps = { "Remotes" } },
	}, { Remotes = fake("Remotes"), DataService = fake("DataService") })
	expect(
		ctx,
		"boot_refuses_cycle",
		refused == false and #calls == 0,
		"a cycle boots nothing at all, ran " .. table.concat(calls, ", ")
	)

	print("TEST SUITE DONE")
end

return {
	name = "architecture-at-scale",
	milestone = "m14-ship",
	run = run,
}
