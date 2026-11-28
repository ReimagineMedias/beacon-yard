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
	-- m16-design-pass: the design fields, before boughtCoins existed.
	m16_profile = {
		coins = 300,
		speedOwned = true,
		legacyImported = true,
		onboardingStep = 5,
		recentPurchaseIds = { "p9" },
		wrenchTier = 2,
		shieldTier = 1,
		prestigeCount = 1,
		wrenchWear = 2,
		markers = { "Rebuild_1" },
		drills = 40,
		questDayKey = 20001,
		questWeekKey = 2857,
		dailySlots = {},
		streak = { count = 3, lastDay = 20001 },
	},
	-- An early design-pass build (before the lesson names), with a
	-- half-filled quest board.
	early_design_profile = {
		coins = 9,
		speedOwned = false,
		legacyImported = true,
		onboardingStep = 5,
		recentPurchaseIds = {},
		upgrades = { Wrench = 2 },
		prestige = 1,
		markers = { "Rebuild_1" },
		drills = 30,
		quests = { day = 20000, week = 2857, daily = {}, weekly = {} },
		streak = { count = 4, lastDay = 19999 },
	},
	-- The same early build with a played quest board, still in the first
	-- board shape (quests = { day, week, daily, weekly }); the retention
	-- lesson moved it into questDayKey, questWeekKey, dailySlots and
	-- weeklySlot.
	early_design_board_profile = {
		coins = 30,
		speedOwned = false,
		legacyImported = true,
		onboardingStep = 5,
		recentPurchaseIds = {},
		wrenchTier = 1,
		quests = {
			day = 20001,
			week = 2857,
			daily = {
				{ id = "PadRun", progress = 10, target = 10, reward = 20, claimed = true },
				{ id = "Survivor", progress = 1, target = 2, reward = 25, claimed = false },
			},
			weekly = { { id = "YardWeek", progress = 4, target = 15, reward = 150, claimed = false } },
		},
		streak = { count = 6, lastDay = 20001, lastGraceDay = 19995 },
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
		local data = DataMigration.reconcile(copy(FIXTURES.early_design_profile) :: { [string]: unknown })
		expect(data.coins).toBe(9)
		-- The early design-pass build saved upgrades and prestige; they move to
		-- the ProgressionProfile names and the old keys go.
		expect(data.wrenchTier).toBe(2)
		expect(data.shieldTier).toBe(0)
		expect(data.prestigeCount).toBe(1)
		expect(data.upgrades).toBeNil()
		expect(data.prestige).toBeNil()
		expect((data.streak :: { count: number }).count).toBe(4)
	end)

	it("gives an m16 profile no bought coins and keeps its coins", function()
		local data = DataMigration.reconcile(copy(FIXTURES.m16_profile) :: { [string]: unknown })
		expect(data.boughtCoins).toBe(0)
		expect(data.coins).toBe(300)
		expect(DataMigration.template().boughtCoins).toBe(0)
	end)

	it("moves the first quest board into the lesson's fields once", function()
		local data = DataMigration.reconcile(copy(FIXTURES.early_design_board_profile) :: { [string]: unknown })
		expect(data.quests).toBeNil()
		expect(data.questDayKey).toBe(20001)
		expect(data.questWeekKey).toBe(2857)
		local daily = data.dailySlots :: { { id: string, progress: number, claimed: boolean } }
		expect(#daily).toBe(2)
		expect(daily[1].claimed).toBe(true)
		expect(daily[2].progress).toBe(1)
		local weekly = data.weeklySlot :: { id: string, progress: number }
		expect(weekly.id).toBe("YardWeek")
		expect(weekly.progress).toBe(4)
		local streak = data.streak :: { count: number, lastDay: number, lastGraceDay: number }
		expect(streak.count).toBe(6)
		expect(streak.lastGraceDay).toBe(19995)
		-- A fresh profile starts with empty slots and keys that never match a day.
		local fresh = DataMigration.template()
		expect(fresh.questDayKey).toBe(-1)
		expect(fresh.questWeekKey).toBe(-1)
		expect(#fresh.dailySlots).toBe(0)
		expect(fresh.weeklySlot).toBeNil()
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
