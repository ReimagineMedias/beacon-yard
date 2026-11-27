--!strict

-- A bag cleans what you put in it, last in and first out.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Bag = require(ReplicatedStorage.Shared.Bag)
local Signal = require(ReplicatedStorage.Shared.Signal)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("Bag.add", function()
	it("returns the item and counts it", function()
		local bag = Bag.new()
		local fn = function() end
		expect(bag:add(fn)).toBe(fn)
		expect(bag:count()).toBe(1)
	end)

	it("calls a function on clean", function()
		local bag = Bag.new()
		local ran = 0
		bag:add(function()
			ran += 1
		end)
		expect(ran).toBe(0)
		bag:clean()
		expect(ran).toBe(1)
	end)

	it("cancels a thread on clean", function()
		local bag = Bag.new()
		local thread = coroutine.create(function()
			coroutine.yield()
		end)
		coroutine.resume(thread)
		bag:add(thread)
		bag:clean()
		expect(coroutine.status(thread)).toBe("dead")
	end)

	it("calls Disconnect on a table", function()
		local bag = Bag.new()
		local item = { calls = 0 }
		function item.Disconnect(self: typeof(item))
			self.calls += 1
		end
		bag:add(item)
		bag:clean()
		expect(item.calls).toBe(1)
	end)

	it("calls Destroy on a table", function()
		local bag = Bag.new()
		local item = { calls = 0 }
		function item.Destroy(self: typeof(item))
			self.calls += 1
		end
		bag:add(item)
		bag:clean()
		expect(item.calls).toBe(1)
	end)

	it("prefers Disconnect over Destroy", function()
		local bag = Bag.new()
		local item = { disconnected = 0, destroyed = 0 }
		function item.Disconnect(self: typeof(item))
			self.disconnected += 1
		end
		function item.Destroy(self: typeof(item))
			self.destroyed += 1
		end
		bag:add(item)
		bag:clean()
		expect(item.disconnected).toBe(1)
		expect(item.destroyed).toBe(0)
	end)

	it("errors at add time for something it cannot clean", function()
		local bag = Bag.new()
		expect(function()
			bag:add(42)
		end).toThrow("Bag.add: cannot clean a number")
		expect(function()
			bag:add({})
		end).toThrow("cannot clean a table")
		expect(bag:count()).toBe(0)
	end)
end)

describe("Bag.connect", function()
	it("connects, returns the connection and disconnects on clean", function()
		local bag = Bag.new()
		local signal = Signal.new() :: Signal.Signal<number>
		local total = 0
		local connection = bag:connect(signal, function(n)
			total += n
		end)
		signal:Fire(2)
		expect(connection.Connected).toBe(true)
		bag:clean()
		signal:Fire(2)
		expect(total).toBe(2)
		expect(connection.Connected).toBe(false)
	end)
end)

describe("Bag.clean", function()
	it("cleans in reverse order", function()
		local bag = Bag.new()
		local log: { number } = {}
		for index = 1, 3 do
			bag:add(function()
				table.insert(log, index)
			end)
		end
		bag:clean()
		expect(log).toEqual({ 3, 2, 1 })
		expect(bag:count()).toBe(0)
	end)

	it("is safe to call twice", function()
		local bag = Bag.new()
		local ran = 0
		bag:add(function()
			ran += 1
		end)
		bag:clean()
		bag:clean()
		expect(ran).toBe(1)
	end)

	it("also cleans items added while cleaning", function()
		local bag = Bag.new()
		local log: { string } = {}
		bag:add(function()
			table.insert(log, "outer")
			bag:add(function()
				table.insert(log, "inner")
			end)
		end)
		bag:clean()
		expect(log).toEqual({ "outer", "inner" })
		expect(bag:count()).toBe(0)
	end)

	it("destroy does the same as clean", function()
		local bag = Bag.new()
		local ran = 0
		bag:add(function()
			ran += 1
		end)
		bag:destroy()
		expect(ran).toBe(1)
	end)
end)

describe("Bag.child", function()
	it("is cleaned when the parent is", function()
		local parent = Bag.new()
		local child = parent:child()
		local ran = 0
		child:add(function()
			ran += 1
		end)
		expect(parent:count()).toBe(1)
		parent:clean()
		expect(ran).toBe(1)
		expect(child:count()).toBe(0)
	end)

	it("can be cleaned alone", function()
		local parent = Bag.new()
		local child = parent:child()
		local ran = 0
		child:add(function()
			ran += 1
		end)
		child:clean()
		parent:clean()
		expect(ran).toBe(1)
	end)
end)
