--!strict

-- The crawler's state table and its re-path throttle. A stun beats every
-- other rule, and a path is only worth computing when it has to be.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local CrawlerBrain = require(ServerStorage.Server.CrawlerBrain)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local function next(state: CrawlerBrain.State, stunned: boolean, distance: number?, failed: boolean): CrawlerBrain.State
	return CrawlerBrain.nextState(state, { stunned = stunned, targetDistance = distance, pathFailed = failed })
end

describe("CrawlerBrain.nextState", function()
	it("stays idle with nobody to chase", function()
		expect(next("Idle", false, nil, false)).toBe("Idle")
	end)

	it("chases a target in sight", function()
		expect(next("Idle", false, 20, false)).toBe("Chase")
	end)

	it("ignores a target out of sight", function()
		expect(next("Idle", false, 60, false)).toBe("Idle")
	end)

	it("attacks inside biting range", function()
		expect(next("Chase", false, 3, false)).toBe("Attack")
	end)

	it("lets a stun beat every other rule", function()
		expect(next("Attack", true, 2, false)).toBe("Stunned")
		expect(next("Idle", true, nil, false)).toBe("Stunned")
	end)

	it("goes back to idle when a stun ends", function()
		expect(next("Stunned", false, 20, false)).toBe("Idle")
	end)

	it("gives up on a failed path", function()
		expect(next("Chase", false, 20, true)).toBe("Idle")
	end)
end)

describe("CrawlerBrain.shouldRepath", function()
	it("repaths at once when the path is blocked ahead", function()
		expect(CrawlerBrain.shouldRepath(1.0, 0.9, 0, true)).toBe(true)
	end)

	it("waits out the interval even when the target moved", function()
		expect(CrawlerBrain.shouldRepath(1.0, 0.9, 10, false)).toBe(false)
	end)

	it("repaths once the target has moved far enough", function()
		expect(CrawlerBrain.shouldRepath(2.0, 1.0, 6, false)).toBe(true)
	end)

	it("keeps the path when the target has barely moved", function()
		expect(CrawlerBrain.shouldRepath(5.0, 1.0, 2, false)).toBe(false)
	end)
end)

describe("CrawlerBrain.agentParams", function()
	it("describes an agent the navigation mesh can be built for", function()
		local params = CrawlerBrain.agentParams()
		expect(typeof(params.AgentRadius)).toBe("number")
		expect(typeof(params.AgentHeight)).toBe("number")
		expect(params.AgentCanClimb).toBe(false)
	end)
end)
