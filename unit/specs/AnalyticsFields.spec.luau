--!strict

-- Custom event fields (Analytics.customFields): up to three strings become CustomField01 to 03,
-- empty ones are dropped and extras are ignored.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local AnalyticsFields = require(ReplicatedStorage.Shared.AnalyticsFields)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("AnalyticsFields.build", function()
	it("maps strings to CustomField01, 02 and 03 in order", function()
		expect(AnalyticsFields.build({ "ok", "Wave 3", "x" })).toEqual({
			CustomField01 = "ok",
			CustomField02 = "Wave 3",
			CustomField03 = "x",
		})
	end)

	it("ignores strings past the third", function()
		local fields = AnalyticsFields.build({ "a", "b", "c", "d" })
		expect(fields).toEqual({ CustomField01 = "a", CustomField02 = "b", CustomField03 = "c" })
	end)

	it("drops empty strings", function()
		expect(AnalyticsFields.build({ "", "b" })).toEqual({ CustomField01 = "b" })
	end)

	it("returns nil for nothing to send", function()
		expect(AnalyticsFields.build(nil)).toBeNil()
		expect(AnalyticsFields.build({})).toBeNil()
		expect(AnalyticsFields.build({ "" })).toBeNil()
	end)
end)
