--!strict

-- MatchRules decides who goes into a match and whether a message from
-- another server can be trusted. Every case is a plain function call.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local MatchRules = require(ServerStorage.Server.MatchRules)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("MatchRules.plan", function()
	it("sends a full group at once", function()
		local group = MatchRules.plan({ { userId = 1, at = 100 }, { userId = 2, at = 101 } }, 101, 2, 20)
		expect(group).toEqual({ 1, 2 })
	end)

	it("takes only as many as the group holds", function()
		local group = MatchRules.plan(
			{ { userId = 1, at = 100 }, { userId = 2, at = 100 }, { userId = 3, at = 100 } },
			100,
			2,
			20
		)
		expect(group).toEqual({ 1, 2 })
	end)

	it("keeps a lone player waiting until the wait is up", function()
		expect(MatchRules.plan({ { userId = 1, at = 100 } }, 105, 2, 20)).toBeNil()
		expect(MatchRules.plan({ { userId = 1, at = 100 } }, 120, 2, 20)).toEqual({ 1 })
	end)

	it("counts a player queued twice once", function()
		expect(MatchRules.plan({ { userId = 1, at = 100 }, { userId = 1, at = 101 } }, 101, 2, 20)).toBeNil()
	end)

	it("sends nobody from an empty queue", function()
		expect(MatchRules.plan({}, 100, 2, 20)).toBeNil()
	end)
end)

describe("MatchRules.readItem", function()
	it("accepts a well-formed entry", function()
		expect(MatchRules.readItem({ userId = 7, at = 5 })).toEqual({ userId = 7, at = 5 })
	end)

	it("rejects a user id that is not a positive whole number", function()
		expect(MatchRules.readItem({ userId = "7", at = 5 })).toBeNil()
		expect(MatchRules.readItem({ userId = -1, at = 5 })).toBeNil()
		expect(MatchRules.readItem({ userId = 1.5, at = 5 })).toBeNil()
	end)

	it("rejects anything that is not a table", function()
		expect(MatchRules.readItem("nope")).toBeNil()
		expect(MatchRules.readItem(nil)).toBeNil()
	end)
end)

describe("MatchRules.readMessage", function()
	it("accepts a server id and a list of players", function()
		expect(MatchRules.readMessage({ serverId = "abc", userIds = { 5, 6 } })).toEqual({
			serverId = "abc",
			userIds = { 5, 6 },
		})
	end)

	it("rejects an empty or missing server id", function()
		expect(MatchRules.readMessage({ serverId = "", userIds = { 1 } })).toBeNil()
		expect(MatchRules.readMessage({ userIds = { 1 } })).toBeNil()
	end)

	it("rejects a list with anything but player ids", function()
		local mixed: { unknown } = { 1, "x" }
		expect(MatchRules.readMessage({ serverId = "abc", userIds = mixed })).toBeNil()
		expect(MatchRules.readMessage({ serverId = "abc", userIds = {} })).toBeNil()
	end)
end)

describe("MatchRules.expectedPlayers", function()
	it("reads the count the lobby sent", function()
		expect(MatchRules.expectedPlayers({ expected = 3 })).toBe(3)
	end)

	it("treats a missing count as a match of one", function()
		expect(MatchRules.expectedPlayers(nil)).toBe(1)
		expect(MatchRules.expectedPlayers({})).toBe(1)
	end)

	it("never expects more than a teleport can carry", function()
		expect(MatchRules.expectedPlayers({ expected = 500 })).toBe(50)
	end)
end)

describe("MatchRules.formatBoard", function()
	it("says so when there are no scores", function()
		expect(MatchRules.formatBoard({}, 10)).toBe("No scores yet")
	end)

	it("lists the best first and stops at the limit", function()
		local rows = { { name = "Ana", score = 90 }, { name = "Bo", score = 40 } }
		expect(MatchRules.formatBoard(rows, 1)).toBe("1. Ana  90")
		expect(MatchRules.formatBoard(rows, 10)).toBe("1. Ana  90\n2. Bo  40")
	end)
end)
