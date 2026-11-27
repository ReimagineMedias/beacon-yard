--!strict

-- The Device Trust policy, level by level, against the recommended
-- policies by genre in Roblox's device trust guide: a leaderboard takes
-- only verified devices (Standard, Full), trading takes any device that has
-- not failed (Unknown, Standard, Full), Pending never opens a sensitive
-- feature, and an unknown feature fails closed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local DeviceTrust = require(ReplicatedStorage.Shared.DeviceTrust)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local LEVELS = { "Pending", "Unknown", "None", "Standard", "Full" }

-- The guide's table, one row per feature: which levels it allows.
local EXPECTED: { [string]: { [string]: boolean } } = {
	leaderboard = { Pending = false, Unknown = false, None = false, Standard = true, Full = true },
	trading = { Pending = false, Unknown = true, None = false, Standard = true, Full = true },
}

describe("DeviceTrust.allowFeature", function()
	for feature, row in EXPECTED do
		it("matches the guide for " .. feature .. " at every level", function()
			for _, level in LEVELS do
				local got = DeviceTrust.allowFeature(level, feature)
				-- The message names the level, so a failure says which cell is wrong.
				expect(level .. " " .. tostring(got)).toBe(level .. " " .. tostring(row[level]))
			end
		end)
	end

	it("lets Unknown devices (Windows, macOS, iOS today) trade", function()
		expect(DeviceTrust.allowFeature("Unknown", "trading")).toBe(true)
	end)

	it("keeps Unknown devices off the shared leaderboard", function()
		expect(DeviceTrust.allowFeature("Unknown", "leaderboard")).toBe(false)
	end)

	it("covers every feature in the policy", function()
		for feature in DeviceTrust.POLICY do
			expect(EXPECTED[feature]).never.toBeNil()
		end
	end)

	it("fails closed on a feature nobody listed", function()
		expect(DeviceTrust.allowFeature("Full", "tradeing")).toBe(false)
	end)
end)
