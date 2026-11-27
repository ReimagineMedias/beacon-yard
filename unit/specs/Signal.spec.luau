--!strict

-- A signal calls its listeners in connect order, and lets you disconnect
-- them, even while it is firing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Signal = require(ReplicatedStorage.Shared.Signal)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("Signal.Fire", function()
	it("runs listeners at once, in connect order, with the values", function()
		local signal = Signal.new() :: Signal.Signal<number, string>
		local log: { string } = {}
		signal:Connect(function(n, s)
			table.insert(log, "a" .. n .. s)
		end)
		signal:Connect(function(n, s)
			table.insert(log, "b" .. n .. s)
		end)
		signal:Fire(1, "x")
		expect(log).toEqual({ "a1x", "b1x" })
	end)

	it("does not run a listener that an earlier listener disconnected", function()
		local signal = Signal.new() :: Signal.Signal<>
		local ran: { string } = {}
		local second: Signal.Connection
		signal:Connect(function()
			table.insert(ran, "first")
			second:Disconnect()
		end)
		second = signal:Connect(function()
			table.insert(ran, "second")
		end)
		signal:Fire()
		expect(ran).toEqual({ "first" })
	end)

	it("lets a listener disconnect itself", function()
		local signal = Signal.new() :: Signal.Signal<>
		local count = 0
		local connection: Signal.Connection
		connection = signal:Connect(function()
			count += 1
			connection:Disconnect()
		end)
		signal:Fire()
		signal:Fire()
		expect(count).toBe(1)
	end)

	it("does not run a listener connected during the Fire", function()
		local signal = Signal.new() :: Signal.Signal<>
		local late = 0
		signal:Connect(function()
			signal:Connect(function()
				late += 1
			end)
		end)
		signal:Fire()
		expect(late).toBe(0)
		signal:Fire()
		expect(late).toBe(1)
	end)

	it("keeps running the others when a listener yields", function()
		local signal = Signal.new() :: Signal.Signal<>
		local reached = false
		signal:Connect(function()
			coroutine.yield()
		end)
		signal:Connect(function()
			reached = true
		end)
		signal:Fire()
		expect(reached).toBe(true)
	end)
end)

describe("Signal.Connect and Disconnect", function()
	it("reports Connected and disconnects safely twice", function()
		local signal = Signal.new() :: Signal.Signal<>
		local connection = signal:Connect(function() end)
		expect(connection.Connected).toBe(true)
		expect(signal:ListenerCount()).toBe(1)
		connection:Disconnect()
		connection:Disconnect()
		expect(connection.Connected).toBe(false)
		expect(signal:ListenerCount()).toBe(0)
	end)
end)

describe("Signal.Once", function()
	it("runs a single time", function()
		local signal = Signal.new() :: Signal.Signal<number>
		local total = 0
		signal:Once(function(n)
			total += n
		end)
		signal:Fire(5)
		signal:Fire(5)
		expect(total).toBe(5)
		expect(signal:ListenerCount()).toBe(0)
	end)
end)

describe("Signal.FireDeferred", function()
	it("runs listeners later, not at once", function()
		local signal = Signal.new() :: Signal.Signal<number>
		local got: number? = nil
		signal:Connect(function(n)
			got = n
		end)
		signal:FireDeferred(7)
		expect(got).toBeNil()
		task.wait()
		expect(got).toBe(7)
	end)

	it("skips a listener disconnected before it ran", function()
		local signal = Signal.new() :: Signal.Signal<>
		local ran = false
		local connection = signal:Connect(function()
			ran = true
		end)
		signal:FireDeferred()
		connection:Disconnect()
		task.wait()
		expect(ran).toBe(false)
	end)
end)

describe("Signal.Wait", function()
	it("yields until the next Fire and returns the values", function()
		local signal = Signal.new() :: Signal.Signal<number, string>
		local gotNumber: number? = nil
		local gotString: string? = nil
		task.spawn(function()
			gotNumber, gotString = signal:Wait()
		end)
		expect(gotNumber).toBeNil()
		expect(signal:ListenerCount()).toBe(1)
		signal:Fire(3, "ok")
		expect(gotNumber).toBe(3)
		expect(gotString).toBe("ok")
		expect(signal:ListenerCount()).toBe(0)
	end)
end)

describe("Signal.DisconnectAll and Destroy", function()
	it("DisconnectAll removes every listener", function()
		local signal = Signal.new() :: Signal.Signal<>
		local first = signal:Connect(function() end)
		signal:Connect(function() end)
		signal:DisconnectAll()
		expect(signal:ListenerCount()).toBe(0)
		expect(first.Connected).toBe(false)
	end)

	it("Destroy does the same", function()
		local signal = Signal.new() :: Signal.Signal<>
		local ran = false
		signal:Connect(function()
			ran = true
		end)
		signal:Destroy()
		signal:Fire()
		expect(signal:ListenerCount()).toBe(0)
		expect(ran).toBe(false)
	end)
end)
