--!strict

-- A schema checks the arguments a client sent to a remote: their types,
-- their count and their limits. A failed check gives a short reason.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local ArgSchema = require(ReplicatedStorage.Shared.ArgSchema)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local function check(schema: ArgSchema.Schema, ...: unknown): (boolean, string?)
	return ArgSchema.check(schema, { ... }, select("#", ...))
end

describe("ArgSchema.check types", function()
	it("accepts arguments of the right types", function()
		local ok, reason = check(
			{ "string", "number", "boolean", "Vector3", "table" },
			"a",
			1,
			true,
			Vector3.new(1, 2, 3),
			{}
		)
		expect(ok).toBe(true)
		expect(reason).toBeNil()
	end)

	it("rejects a wrong type with the argument number", function()
		local ok, reason = check({ "string", "number" }, "a", "b")
		expect(ok).toBe(false)
		expect(reason).toBe("arg 2: expected number")
	end)

	it("rejects a missing required argument", function()
		local ok, reason = check({ "string", "number" }, "a")
		expect(ok).toBe(false)
		expect(reason).toBe("arg 2: missing")
	end)

	it("rejects more arguments than the schema", function()
		local ok, reason = check({ "string" }, "a", "b")
		expect(ok).toBe(false)
		expect(reason).toBe("too many arguments")
	end)

	it("counts a trailing nil as an extra argument", function()
		local ok = check({ "string" }, "a", nil)
		expect(ok).toBe(false)
	end)

	it("accepts a missing optional argument", function()
		expect((check({ "string", { type = "number", optional = true } }, "a"))).toBe(true)
		expect((check({ { type = "number", optional = true } }, nil))).toBe(true)
	end)

	it("still checks an optional argument that is present", function()
		local ok, reason = check({ { type = "number", optional = true } }, "x")
		expect(ok).toBe(false)
		expect(reason).toBe("arg 1: expected number")
	end)

	it("only checks the type of a table", function()
		expect((check({ "table" }, { 1, 2, 3 }))).toBe(true)
		expect((check({ "table" }, "no"))).toBe(false)
	end)
end)

describe("ArgSchema.check numbers", function()
	it("rejects NaN and infinity", function()
		expect((check({ "number" }, 0 / 0))).toBe(false)
		expect((check({ "number" }, math.huge))).toBe(false)
		expect((check({ "number" }, -math.huge))).toBe(false)
	end)

	it("enforces min and max, and allows the bounds", function()
		local schema: ArgSchema.Schema = { { type = "number", min = 1, max = 5 } }
		expect((check(schema, 0))).toBe(false)
		expect((check(schema, 6))).toBe(false)
		expect((check(schema, 1))).toBe(true)
		expect((check(schema, 5))).toBe(true)
	end)

	it("enforces integer only when asked", function()
		expect((check({ { type = "number", integer = true } }, 1.5))).toBe(false)
		expect((check({ { type = "number", integer = true } }, 2))).toBe(true)
		expect((check({ "number" }, 1.5))).toBe(true)
	end)
end)

describe("ArgSchema.check strings", function()
	it("limits length to 200 by default", function()
		expect((check({ "string" }, string.rep("a", 200)))).toBe(true)
		expect((check({ "string" }, string.rep("a", 201)))).toBe(false)
	end)

	it("uses maxLength when given", function()
		local schema: ArgSchema.Schema = { { type = "string", maxLength = 3 } }
		expect((check(schema, "abc"))).toBe(true)
		expect((check(schema, "abcd"))).toBe(false)
	end)

	it("limits a string to the oneOf list", function()
		local schema: ArgSchema.Schema = { { type = "string", oneOf = { "buy", "sell" } } }
		expect((check(schema, "buy"))).toBe(true)
		expect((check(schema, "steal"))).toBe(false)
	end)
end)

describe("ArgSchema.check Vector3", function()
	it("rejects a non-finite component", function()
		expect((check({ "Vector3" }, Vector3.new(0 / 0, 0, 0)))).toBe(false)
		expect((check({ "Vector3" }, Vector3.new(0, math.huge, 0)))).toBe(false)
		expect((check({ "Vector3" }, Vector3.new(0, 0, -math.huge)))).toBe(false)
	end)

	it("enforces maxMagnitude", function()
		local schema: ArgSchema.Schema = { { type = "Vector3", maxMagnitude = 10 } }
		expect((check(schema, Vector3.new(6, 8, 0)))).toBe(true)
		expect((check(schema, Vector3.new(0, 0, 11)))).toBe(false)
	end)

	it("has no length limit without maxMagnitude", function()
		expect((check({ "Vector3" }, Vector3.new(1e6, 0, 0)))).toBe(true)
	end)
end)

describe("ArgSchema.describe", function()
	it("lists the types and marks optional ones", function()
		expect(ArgSchema.describe({ "string", { type = "number", optional = true } })).toBe("(string, number?)")
	end)

	it("describes an empty schema", function()
		expect(ArgSchema.describe({})).toBe("()")
	end)
end)
