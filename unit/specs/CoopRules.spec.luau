--!strict

-- The two-lever repair needs two present players inside the window.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local CoopRules = require(ReplicatedStorage.Shared.CoopRules)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local A, B, C = 101, 202, 303
local BOTH = { [A] = true, [B] = true }

describe("CoopRules.available", function()
	it("hides the repair from a solo player or an empty server", function()
		expect(CoopRules.available(1)).toBe(false)
		expect(CoopRules.available(0)).toBe(false)
	end)

	it("shows the repair to two or more players", function()
		expect(CoopRules.available(2)).toBe(true)
		expect(CoopRules.available(8)).toBe(true)
	end)
end)

describe("CoopRules.pull", function()
	it("sets the lever without changing the old table", function()
		local empty: CoopRules.Levers = {}
		local one = CoopRules.pull(empty, "left", A, 10)
		expect(one.left).never.toBeNil()
		expect(one.left and one.left.userId).toBe(A)
		expect(one.left and one.left.at).toBe(10)
		expect(empty.left).toBeNil()
	end)

	it("ignores an unknown lever name", function()
		local one = CoopRules.pull({}, "left", A, 10)
		local same = CoopRules.pull(one, "middle", B, 11)
		expect(same.left and same.left.userId).toBe(A)
		expect(same.right).toBeNil()
	end)

	it("lets go of the other lever when one player pulls both", function()
		local one = CoopRules.pull({}, "left", A, 10)
		local solo = CoopRules.pull(one, "right", A, 10.5)
		expect(solo.left).toBeNil()
		expect(CoopRules.isRepaired(solo, 10.6, BOTH)).toBe(false)
	end)
end)

describe("CoopRules.isRepaired", function()
	local one = CoopRules.pull({}, "left", A, 10)
	local two = CoopRules.pull(one, "right", B, 11)

	it("repairs with two players one second apart", function()
		expect(CoopRules.isRepaired(two, 11.2, BOTH)).toBe(true)
	end)

	it("rejects both levers by the same user", function()
		local forged: CoopRules.Levers = { left = { userId = A, at = 10 }, right = { userId = A, at = 10.2 } }
		expect(CoopRules.isRepaired(forged, 10.3, BOTH)).toBe(false)
	end)

	it("rejects pulls further apart than the window", function()
		local late = CoopRules.pull(one, "right", B, 12)
		expect(CoopRules.isRepaired(late, 12, BOTH)).toBe(false)
	end)

	it("counts exactly the window as inside", function()
		local edge = CoopRules.pull(one, "right", B, 11.5)
		expect(CoopRules.isRepaired(edge, 11.5, BOTH)).toBe(true)
	end)

	it("rejects a stale pair", function()
		expect(CoopRules.isRepaired(two, 13, BOTH)).toBe(false)
	end)

	it("rejects a puller who left the server", function()
		expect(CoopRules.isRepaired(two, 11.2, { [A] = true })).toBe(false)
		expect(CoopRules.isRepaired(two, 11.2, { [A] = true, [C] = true })).toBe(false)
	end)

	it("needs both levers", function()
		expect(CoopRules.isRepaired(one, 10, BOTH)).toBe(false)
	end)
end)

describe("CoopRules.crewProgress", function()
	it("sums contributions", function()
		expect(CoopRules.crewProgress({ [A] = 30, [B] = 40 }, 100)).toBe(70)
	end)

	it("caps one player at half the goal", function()
		expect(CoopRules.crewProgress({ [A] = 90, [B] = 5 }, 100)).toBe(55)
	end)

	it("never passes the goal", function()
		expect(CoopRules.crewProgress({ [A] = 60, [B] = 60, [C] = 60 }, 100)).toBe(100)
	end)

	it("counts a negative amount as 0", function()
		expect(CoopRules.crewProgress({ [A] = -20, [B] = 10 }, 100)).toBe(10)
	end)

	it("is 0 with no contributions", function()
		expect(CoopRules.crewProgress({}, 100)).toBe(0)
	end)
end)
