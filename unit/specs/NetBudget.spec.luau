--!strict

-- NetBudget turns recorded byte counts into bytes per second for each
-- system. These specs cover the window, the total, the report order and
-- the over-budget flag, and the payload size estimate.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local NetBudget = require(ReplicatedStorage.Shared.NetBudget)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("NetBudget rate", function()
	it("is 0 for a system never seen", function()
		local meter = NetBudget.new(5)
		expect(meter:rate("Drone", 10)).toBe(0)
	end)

	it("is bytes over the window", function()
		local meter = NetBudget.new(5)
		meter:record("Drone", 100, 1)
		meter:record("Drone", 150, 2)
		expect(meter:rate("Drone", 3)).toBe(50)
	end)

	it("drops entries older than the window", function()
		local meter = NetBudget.new(5)
		meter:record("Drone", 500, 0)
		meter:record("Drone", 100, 8)
		expect(meter:rate("Drone", 10)).toBe(20)
	end)

	it("keeps an entry exactly at the window edge", function()
		local meter = NetBudget.new(5)
		meter:record("Drone", 50, 5)
		expect(meter:rate("Drone", 10)).toBe(10)
	end)

	it("keeps systems apart", function()
		local meter = NetBudget.new(1)
		meter:record("A", 10, 1)
		meter:record("B", 30, 1)
		expect(meter:rate("A", 1)).toBe(10)
		expect(meter:rate("B", 1)).toBe(30)
	end)
end)

describe("NetBudget total", function()
	it("is 0 when empty", function()
		expect(NetBudget.new(5):total(1)).toBe(0)
	end)

	it("adds every system", function()
		local meter = NetBudget.new(2)
		meter:record("A", 10, 1)
		meter:record("B", 30, 1)
		expect(meter:total(1)).toBe(20)
	end)

	it("leaves out expired entries", function()
		local meter = NetBudget.new(2)
		meter:record("A", 10, 0)
		meter:record("B", 30, 9)
		expect(meter:total(10)).toBe(15)
	end)
end)

describe("NetBudget report", function()
	it("sorts by rate descending, then by name", function()
		local meter = NetBudget.new(1)
		meter:record("Zed", 10, 1)
		meter:record("Amy", 10, 1)
		meter:record("Big", 90, 1)
		local rows = meter:report(1, {})
		expect(rows).toHaveLength(3)
		expect(rows[1].system).toBe("Big")
		expect(rows[2].system).toBe("Amy")
		expect(rows[3].system).toBe("Zed")
	end)

	it("flags only the systems over budget", function()
		local meter = NetBudget.new(1)
		meter:record("Drone", 200, 1)
		meter:record("Chat", 50, 1)
		local rows = meter:report(1, { Drone = 100, Chat = 50 })
		expect(rows[1].system).toBe("Drone")
		expect(rows[1].budget).toBe(100)
		expect(rows[1].over).toBe(true)
		expect(rows[2].system).toBe("Chat")
		expect(rows[2].over).toBe(false)
	end)

	it("has a nil budget and is not over for an unbudgeted system", function()
		local meter = NetBudget.new(1)
		meter:record("Drone", 999, 1)
		local rows = meter:report(1, {})
		expect(rows[1].budget).toBeNil()
		expect(rows[1].over).toBe(false)
	end)

	it("lists a budgeted system that sent nothing", function()
		local meter = NetBudget.new(1)
		local rows = meter:report(1, { Quiet = 10 })
		expect(rows).toHaveLength(1)
		expect(rows[1].system).toBe("Quiet")
		expect(rows[1].bytesPerSecond).toBe(0)
		expect(rows[1].over).toBe(false)
	end)
end)

describe("NetBudget.payloadBytes", function()
	it("sizes a buffer by its length", function()
		expect(NetBudget.payloadBytes(buffer.create(12))).toBe(12)
	end)

	it("sizes a string by length plus 2", function()
		expect(NetBudget.payloadBytes("abc")).toBe(5)
	end)

	it("sizes the simple types", function()
		expect(NetBudget.payloadBytes(3.5)).toBe(9)
		expect(NetBudget.payloadBytes(true)).toBe(2)
		expect(NetBudget.payloadBytes(nil)).toBe(1)
		expect(NetBudget.payloadBytes(Vector3.new(1, 2, 3))).toBe(13)
	end)

	it("sizes a table as 2 plus its keys and values", function()
		expect(NetBudget.payloadBytes({})).toBe(2)
		expect(NetBudget.payloadBytes({ a = 1 })).toBe(2 + 3 + 9)
		expect(NetBudget.payloadBytes({ a = true, b = "x" })).toBe(2 + 3 + 2 + 3 + 3)
	end)

	it("sizes nested tables", function()
		expect(NetBudget.payloadBytes({ k = { 1 } })).toBe(2 + 3 + (2 + 9 + 9))
	end)
end)
