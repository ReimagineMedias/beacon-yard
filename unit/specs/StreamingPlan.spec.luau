--!strict

-- The streaming plan names real modes, and anything unlisted is Default.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local StreamingPlan = require(ReplicatedStorage.Shared.StreamingPlan)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("StreamingPlan", function()
	it("uses only ModelStreamingMode names", function()
		expect(StreamingPlan.problems()).toEqual({})
	end)

	it("keeps the beacon on every client and the crawler whole", function()
		expect(StreamingPlan.modeFor("Beacon")).toBe("Persistent")
		expect(StreamingPlan.modeFor("Crawler")).toBe("Atomic")
	end)

	it("leaves anything unlisted to the engine", function()
		expect(StreamingPlan.modeFor("Gate")).toBe("Default")
	end)
end)
