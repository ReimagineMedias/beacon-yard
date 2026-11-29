--!strict

-- The delayed-restart notice says whole minutes rounded up, and the
-- last reminder is one minute before the restart.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local RestartPlan = require(ReplicatedStorage.Shared.RestartPlan)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("RestartPlan.minutes", function()
	it("rounds up and never says less than 1", function()
		expect(RestartPlan.minutes(600)).toBe(10)
		expect(RestartPlan.minutes(601)).toBe(11)
		expect(RestartPlan.minutes(61)).toBe(2)
		expect(RestartPlan.minutes(60)).toBe(1)
		expect(RestartPlan.minutes(5)).toBe(1)
		expect(RestartPlan.minutes(0)).toBe(1)
		expect(RestartPlan.minutes(-30)).toBe(1)
	end)
end)

describe("RestartPlan.message", function()
	it("names the minutes", function()
		expect(RestartPlan.message(300)).toBe("Server restarting for an update in 5 min")
		expect(RestartPlan.message(45)).toBe("Server restarting for an update in 1 min")
	end)
end)

describe("RestartPlan.reminderDelay", function()
	it("waits until one minute is left", function()
		expect(RestartPlan.reminderDelay(300)).toBe(240)
		expect(RestartPlan.reminderDelay(61)).toBe(1)
	end)

	it("sends no reminder when one minute or less is left", function()
		expect(RestartPlan.reminderDelay(60)).toBeNil()
		expect(RestartPlan.reminderDelay(10)).toBeNil()
	end)
end)
