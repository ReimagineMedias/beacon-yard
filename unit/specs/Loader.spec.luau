--!strict

-- The service loader: dependency order, ties by name, cycles, unknown
-- dependencies, roots, and a boot that runs every init before any start
-- and hands each start only the modules it declared. These are the
-- checks of the architecture-at-scale challenge, run against the module
-- the game boots with.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Loader = require(ServerStorage.Server.Loader)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

type ServiceSpec = Loader.ServiceSpec
type Module = Loader.Module

local YARD: { ServiceSpec } = {
	{ name = "Remotes", deps = {} },
	{ name = "DataMigration", deps = {} },
	{ name = "DataService", deps = { "DataMigration", "Remotes" } },
	{ name = "Analytics", deps = { "DataService" } },
	{ name = "FlagService", deps = { "Remotes" } },
	{ name = "CoinService", deps = { "Analytics", "DataService", "FlagService", "Remotes" } },
	{ name = "PassService", deps = { "DataService", "Remotes" } },
	{ name = "SettingsService", deps = { "Remotes" } },
	{ name = "WorldLook", deps = {} },
}

local function shuffled(list: { ServiceSpec }, seed: number): { ServiceSpec }
	local copy = table.clone(list)
	local state = seed
	for i = #copy, 2, -1 do
		-- A small generator, so the spec is the same on every run.
		state = (state * 75 + 74) % 65537
		local j = state % i + 1
		copy[i], copy[j] = copy[j], copy[i]
	end
	return copy
end

local function sorted(list: { string }?): { string }
	local copy = table.clone(list or {})
	table.sort(copy)
	return copy
end

describe("Loader.order", function()
	it("puts every dependency before the service that needs it", function()
		local order = Loader.order(YARD)
		expect(order).never.toBeNil()
		local names = order or {}
		expect(#names).toBe(#YARD)
		for _, spec in YARD do
			for _, dep in spec.deps do
				expect(table.find(names, dep) or math.huge).toBeLessThan(table.find(names, spec.name) or 0)
			end
		end
	end)

	it("gives the same order whatever the order of the list", function()
		local expected = Loader.order(YARD)
		expect(Loader.order(shuffled(YARD, 7))).toEqual(expected)
		expect(Loader.order(shuffled(YARD, 99))).toEqual(expected)
	end)

	it("breaks ties by name", function()
		local order = Loader.order({
			{ name = "WorldLook", deps = {} },
			{ name = "AnnounceService", deps = {} },
			{ name = "PolicyProbe", deps = {} },
		})
		expect(order).toEqual({ "AnnounceService", "PolicyProbe", "WorldLook" })
	end)

	it("takes the first ready name, then looks again", function()
		local order = Loader.order({
			{ name = "Zed", deps = {} },
			{ name = "Alpha", deps = { "Zed" } },
			{ name = "Mid", deps = {} },
		})
		expect(order).toEqual({ "Mid", "Zed", "Alpha" })
	end)

	it("names the loop of a cycle and leaves out bystanders", function()
		local order, err = Loader.order({
			{ name = "Remotes", deps = {} },
			{ name = "RoundService", deps = { "DroneService", "Remotes" } },
			{ name = "DroneService", deps = { "RoundService" } },
		})
		expect(order).toBeNil()
		expect(err).toBe("cycle: DroneService -> RoundService -> DroneService")
	end)

	it("treats a service that needs itself as a cycle", function()
		local order, err = Loader.order({ { name = "Analytics", deps = { "Analytics" } } })
		expect(order).toBeNil()
		expect(err).toBe("cycle: Analytics -> Analytics")
	end)

	it("rejects a dependency that no spec names", function()
		local order, err = Loader.order({ { name = "CoinService", deps = { "QuestService" } } })
		expect(order).toBeNil()
		expect(err).toBe("unknown dependency: CoinService needs QuestService")
	end)

	it("returns only the roots and what they need", function()
		local order = Loader.order(YARD, { "PassService", "SettingsService" })
		expect(order).toEqual({ "DataMigration", "Remotes", "DataService", "PassService", "SettingsService" })
	end)

	it("rejects a root that is not a service", function()
		local order, err = Loader.order(YARD, { "NoSuchService" })
		expect(order).toBeNil()
		expect(err).toBe("unknown service: NoSuchService")
	end)
end)

describe("Loader.boot", function()
	local function fakes(calls: { string }, received: { [string]: { string } }): { [string]: Module }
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
					received[name] = sorted(names)
				end,
			}
		end
		return { Remotes = fake("Remotes"), DataService = fake("DataService"), CoinService = fake("CoinService") }
	end

	it("runs every init before any start and skips a missing init", function()
		local calls: { string } = {}
		local modules = fakes(calls, {})
		modules.Remotes.init = nil
		local ok = Loader.boot({
			{ name = "CoinService", deps = { "DataService", "Remotes" } },
			{ name = "DataService", deps = { "Remotes" } },
			{ name = "Remotes", deps = {} },
		}, modules)
		expect(ok).toBe(true)
		expect(calls).toEqual({
			"init DataService",
			"init CoinService",
			"start Remotes",
			"start DataService",
			"start CoinService",
		})
	end)

	it("hands each start exactly the modules it declared", function()
		local received: { [string]: { string } } = {}
		Loader.boot({
			{ name = "Remotes", deps = {} },
			{ name = "DataService", deps = { "Remotes" } },
			{ name = "CoinService", deps = { "DataService", "Remotes" } },
		}, fakes({}, received))
		expect(received.CoinService).toEqual({ "DataService", "Remotes" })
		expect(received.Remotes).toEqual({})
	end)

	it("boots only the roots and what they need", function()
		local calls: { string } = {}
		Loader.boot({
			{ name = "Remotes", deps = {} },
			{ name = "DataService", deps = { "Remotes" } },
			{ name = "CoinService", deps = { "DataService" } },
		}, fakes(calls, {}), { "DataService" })
		expect(calls).toEqual({ "init Remotes", "init DataService", "start Remotes", "start DataService" })
	end)

	it("calls nothing when the list has a cycle", function()
		local calls: { string } = {}
		local ok, err = Loader.boot({
			{ name = "Remotes", deps = { "DataService" } },
			{ name = "DataService", deps = { "Remotes" } },
		}, fakes(calls, {}))
		expect(ok).toBe(false)
		expect(err).toBe("cycle: DataService -> Remotes -> DataService")
		expect(#calls).toBe(0)
	end)
end)
