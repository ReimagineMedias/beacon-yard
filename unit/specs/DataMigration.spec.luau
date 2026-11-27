--!strict

-- The import of the BeaconYard_v1 record from m07 and earlier. Old
-- records are data nobody controls, so every field is read defensively.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local DataMigration = require(ServerStorage.Server.DataMigration)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("DataMigration.apply", function()
	it("copies coins and the speed upgrade, rounding coins down", function()
		local data = DataMigration.template()
		local imported = DataMigration.apply(data, { coins = 120.7, speedOwned = true })
		expect(imported).toBe(true)
		expect(data.coins).toBe(120)
		expect(data.speedOwned).toBe(true)
		expect(data.legacyImported).toBe(true)
	end)

	it("imports only once", function()
		local data = DataMigration.template()
		DataMigration.apply(data, { coins = 10, speedOwned = false })
		expect(DataMigration.apply(data, { coins = 999, speedOwned = true })).toBe(false)
		expect(data.coins).toBe(10)
		expect(data.speedOwned).toBe(false)
	end)

	it("adds to coins already earned instead of replacing them", function()
		local data = DataMigration.template()
		data.coins = 15
		DataMigration.apply(data, { coins = 30, speedOwned = false })
		expect(data.coins).toBe(45)
	end)

	it("turns a broken record into zero coins", function()
		local data = DataMigration.template()
		expect(DataMigration.apply(data, { coins = -5, speedOwned = "yes" })).toBe(true)
		expect(data.coins).toBe(0)
		expect(data.speedOwned).toBe(false)
	end)

	it("marks a player with no old record as looked at", function()
		local data = DataMigration.template()
		expect(DataMigration.apply(data, nil)).toBe(false)
		expect(data.legacyImported).toBe(true)
	end)
end)

-- Frozen fixtures: one stored value for every shape the save has had.
-- Never edit one; add a new fixture when the shape changes. Each must load
-- into a complete profile, and loading twice must change nothing.
local FIXTURES: { [string]: { [string]: unknown } } = {
	-- m06 to m09: the hand-rolled BeaconYard_v1 record, with its own lock.
	v1_record = { coins = 120, speedOwned = true, sessionJob = "job-1", sessionAt = 1000 },
	-- m10 and m11: the first ProfileStore profile.
	m10_profile = { coins = 40, speedOwned = false, legacyImported = true },
	-- m12 and m13: the onboarding step joined the profile.
	m12_profile = { coins = 75, speedOwned = true, legacyImported = true, onboardingStep = 3 },
	-- m14: receipts saved with the coins.
	m14_profile = {
		coins = 210,
		speedOwned = true,
		legacyImported = true,
		onboardingStep = 5,
		recentPurchaseIds = { "p1", "p2" },
	},
}

local function copy(value: unknown): unknown
	if typeof(value) ~= "table" then
		return value
	end
	local out = {}
	for key, item in value :: { [unknown]: unknown } do
		out[key] = copy(item)
	end
	return out
end

describe("DataMigration fixtures", function()
	it("loads every stored shape into a complete profile", function()
		local template = (DataMigration.template() :: unknown) :: { [string]: unknown }
		for name, fixture in FIXTURES do
			local data = DataMigration.reconcile(copy(fixture) :: { [string]: unknown })
			for key in template do
				expect(data[key] ~= nil and name or name .. " missing " .. key).toBe(name)
			end
		end
	end)

	it("keeps every value a fixture already had", function()
		local data = DataMigration.reconcile(copy(FIXTURES.m14_profile) :: { [string]: unknown })
		expect(data.coins).toBe(210)
		expect(data.speedOwned).toBe(true)
		expect(data.onboardingStep).toBe(5)
		expect(data.recentPurchaseIds).toEqual({ "p1", "p2" })
	end)

	it("is idempotent: loading twice changes nothing", function()
		for _, fixture in FIXTURES do
			local once = DataMigration.reconcile(copy(fixture) :: { [string]: unknown })
			local twice = DataMigration.reconcile(copy(once) :: { [string]: unknown })
			expect(twice).toEqual(once)
		end
	end)

	it("imports the v1 record once, however often the profile loads", function()
		local data = DataMigration.template()
		expect(DataMigration.apply(data, FIXTURES.v1_record)).toBe(true)
		expect(DataMigration.apply(data, FIXTURES.v1_record)).toBe(false)
		expect(data.coins).toBe(120)
		expect(data.speedOwned).toBe(true)
	end)
end)
