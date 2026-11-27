--!strict

-- A scope removes everything tied to a key when the key leaves.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Scope = require(ReplicatedStorage.Shared.Scope)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("Scope.join and bag", function()
	it("creates a bag once per key", function()
		local scope = Scope.new() :: Scope.Scope<string>
		local first = scope:join("ann")
		expect(scope:join("ann")).toBe(first)
		expect(scope:bag("ann")).toBe(first)
		expect(scope:join("bob")).never.toBe(first)
	end)

	it("has no bag for an unknown key", function()
		local scope = Scope.new() :: Scope.Scope<string>
		expect(scope:bag("ann")).toBeNil()
	end)
end)

describe("Scope.track", function()
	it("returns the same map", function()
		local scope = Scope.new() :: Scope.Scope<string>
		local map: { [string]: number } = {}
		expect(scope:track("coins", map)).toBe(map)
	end)
end)

describe("Scope.leave", function()
	it("cleans the bag, clears every map and drops the bag", function()
		local scope = Scope.new() :: Scope.Scope<string>
		local coins = scope:track("coins", {} :: { [string]: number })
		local names = scope:track("names", {} :: { [string]: string })
		coins.ann = 5
		coins.bob = 7
		names.ann = "Ann"
		local ran = 0
		scope:join("ann"):add(function()
			ran += 1
		end)
		scope:leave("ann")
		expect(ran).toBe(1)
		expect(coins.ann).toBeNil()
		expect(names.ann).toBeNil()
		expect(coins.bob).toBe(7)
		expect(scope:bag("ann")).toBeNil()
	end)

	it("cleans the bag before it removes the entries", function()
		local scope = Scope.new() :: Scope.Scope<string>
		local coins = scope:track("coins", {} :: { [string]: number })
		coins.ann = 5
		local seen: number? = nil
		scope:join("ann"):add(function()
			seen = coins.ann
		end)
		scope:leave("ann")
		expect(seen).toBe(5)
	end)

	it("is safe for an unknown key", function()
		local scope = Scope.new() :: Scope.Scope<string>
		scope:leave("nobody")
		expect(scope:leaks().bags).toBe(0)
	end)
end)

describe("Scope.leaks", function()
	it("counts entries by name plus bags", function()
		local scope = Scope.new() :: Scope.Scope<string>
		local coins = scope:track("coins", {} :: { [string]: number })
		coins.ann = 1
		coins.bob = 2
		scope:join("ann")
		expect(scope:leaks()).toEqual({ coins = 2, bags = 1 })
	end)

	it("is all zero after 200 joins and 200 leaves", function()
		local scope = Scope.new() :: Scope.Scope<number>
		local coins = scope:track("coins", {} :: { [number]: number })
		local levels = scope:track("levels", {} :: { [number]: string })
		local ran = 0
		for key = 1, 200 do
			coins[key] = key
			levels[key] = "L" .. key
			scope:join(key):add(function()
				ran += 1
			end)
		end
		expect(scope:leaks()).toEqual({ coins = 200, levels = 200, bags = 200 })
		for key = 1, 200 do
			scope:leave(key)
		end
		expect(ran).toBe(200)
		expect(scope:leaks()).toEqual({ coins = 0, levels = 0, bags = 0 })
	end)
end)
