--!strict

-- A token bucket limits how often something can happen: it starts full,
-- each take costs tokens, and time refills them up to the capacity.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local TokenBucket = require(ReplicatedStorage.Shared.TokenBucket)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("TokenBucket.new", function()
	it("starts full and then runs dry", function()
		local bucket = TokenBucket.new(3, 1, 0)
		expect(bucket:take(0)).toBe(true)
		expect(bucket:take(0)).toBe(true)
		expect(bucket:take(0)).toBe(true)
		expect(bucket:take(0)).toBe(false)
	end)

	it("refills by elapsed time", function()
		local bucket = TokenBucket.new(2, 1, 0)
		bucket:take(0, 2)
		expect(bucket:take(0.5)).toBe(false)
		expect(bucket:take(1)).toBe(true)
		expect(bucket:take(1)).toBe(false)
	end)

	it("never refills above capacity", function()
		local bucket = TokenBucket.new(2, 1, 0)
		expect(bucket:take(1000)).toBe(true)
		expect(bucket:take(1000)).toBe(true)
		expect(bucket:take(1000)).toBe(false)
	end)

	it("refills nothing when the clock goes backwards", function()
		local bucket = TokenBucket.new(1, 1, 10)
		expect(bucket:take(10)).toBe(true)
		expect(bucket:take(5)).toBe(false)
		expect(bucket:take(10)).toBe(false)
		expect(bucket:take(11)).toBe(true)
	end)

	it("takes a custom cost, and refuses a cost above the tokens", function()
		local bucket = TokenBucket.new(5, 0, 0)
		expect(bucket:take(0, 3)).toBe(true)
		expect(bucket:take(0, 3)).toBe(false)
		expect(bucket:take(0, 2)).toBe(true)
		expect(bucket:take(0)).toBe(false)
	end)

	it("keeps the tokens when a take is refused", function()
		local bucket = TokenBucket.new(2, 0, 0)
		expect(bucket:take(0, 3)).toBe(false)
		expect(bucket:take(0, 2)).toBe(true)
	end)
end)

describe("TokenBucket.keyed", function()
	it("gives a new key a full bucket", function()
		local keyed = TokenBucket.keyed(1, 0)
		expect(keyed:take("a", 0)).toBe(true)
		expect(keyed:take("a", 0)).toBe(false)
		expect(keyed:take("b", 0)).toBe(true)
	end)

	it("counts the keys it holds", function()
		local keyed = TokenBucket.keyed(1, 1)
		expect(keyed:count()).toBe(0)
		keyed:take("a", 0)
		keyed:take("a", 1)
		keyed:take("b", 1)
		expect(keyed:count()).toBe(2)
	end)

	it("forgets a key, which then starts full again", function()
		local keyed = TokenBucket.keyed(1, 0)
		keyed:take("a", 0)
		keyed:forget("a")
		expect(keyed:count()).toBe(0)
		expect(keyed:take("a", 0)).toBe(true)
	end)

	it("ignores forgetting a key it does not hold", function()
		local keyed = TokenBucket.keyed(1, 0)
		keyed:take("a", 0)
		keyed:forget("zzz")
		expect(keyed:count()).toBe(1)
	end)

	it("honours the cost", function()
		local keyed = TokenBucket.keyed(4, 0)
		expect(keyed:take(7, 0, 4)).toBe(true)
		expect(keyed:take(7, 0)).toBe(false)
	end)
end)
