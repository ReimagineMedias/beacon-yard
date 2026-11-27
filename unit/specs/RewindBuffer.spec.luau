--!strict

-- The rewind buffer keeps recent drone positions so the server can ask
-- where a target was when the player saw it. These specs are the server
-- authority challenge checks: the history and its lookup, the clamped
-- rewind time, the swing-against-sphere test and the lagged swing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local RewindBuffer = require(ReplicatedStorage.Shared.RewindBuffer)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local DRONE_SPEED = 12
local WRENCH_RANGE = 14
local HIT_RADIUS = 2

local function near(a: Vector3?, b: Vector3): boolean
	return a ~= nil and (a - b).Magnitude < 1e-6
end

-- The drone flies east along x at DRONE_SPEED, sampled ten times a second.
local function flight(): RewindBuffer.History
	local h = RewindBuffer.new()
	for i = 0, 15 do
		local t = i / 10
		RewindBuffer.push(h, t, Vector3.new(t * DRONE_SPEED, 4, 0))
	end
	return h
end

describe("RewindBuffer.at", function()
	it("blends the two samples around t", function()
		expect(near(RewindBuffer.at(flight(), 1.25), Vector3.new(15, 4, 0))).toBe(true)
	end)

	it("answers an exact sample time", function()
		expect(near(RewindBuffer.at(flight(), 1.0), Vector3.new(12, 4, 0))).toBe(true)
	end)

	it("holds the newest after the history", function()
		expect(near(RewindBuffer.at(flight(), 2.0), Vector3.new(18, 4, 0))).toBe(true)
	end)

	it("holds the oldest kept sample before the history", function()
		expect(near(RewindBuffer.at(flight(), 0.1), Vector3.new(6, 4, 0))).toBe(true)
	end)

	it("has no position for an empty history", function()
		expect(RewindBuffer.at(RewindBuffer.new(), 1)).toBeNil()
	end)
end)

describe("RewindBuffer.push", function()
	it("keeps about one second of samples", function()
		local long = RewindBuffer.new()
		for i = 0, 600 do
			RewindBuffer.push(long, i / 60, Vector3.new(i, 0, 0))
		end
		expect(#long.samples).toBeLessThanOrEqual(62)
		expect(#long.samples).toBeGreaterThanOrEqual(60)
	end)
end)

describe("RewindBuffer.rewindTime", function()
	it("allows a claim inside the limit", function()
		expect(RewindBuffer.rewindTime(100, 99.8)).toBeCloseTo(99.8, 9)
	end)

	it("clamps a claim to MAX_REWIND", function()
		expect(RewindBuffer.rewindTime(100, 98)).toBeCloseTo(99.5, 9)
	end)

	it("clamps a claim from the future to now", function()
		expect(RewindBuffer.rewindTime(100, 101)).toBe(100)
	end)

	it("means now for NaN, a string, infinity and nothing", function()
		expect(RewindBuffer.rewindTime(100, 0 / 0)).toBe(100)
		expect(RewindBuffer.rewindTime(100, "99.9")).toBe(100)
		expect(RewindBuffer.rewindTime(100, -math.huge)).toBe(100)
		expect(RewindBuffer.rewindTime(100, nil)).toBe(100)
	end)
end)

describe("RewindBuffer.rayHitsSphere", function()
	local origin = Vector3.new(0, 4, 0)
	local swing = Vector3.new(0, 0, -WRENCH_RANGE)

	it("hits a drone straight ahead", function()
		expect(RewindBuffer.rayHitsSphere(origin, swing, Vector3.new(0, 4, -10), HIT_RADIUS)).toBe(true)
	end)

	it("hits a drone beside the middle of the swing", function()
		expect(RewindBuffer.rayHitsSphere(origin, swing, Vector3.new(1.5, 4, -6), HIT_RADIUS)).toBe(true)
	end)

	it("misses a drone past the wrench's reach", function()
		expect(RewindBuffer.rayHitsSphere(origin, swing, Vector3.new(0, 4, -17), HIT_RADIUS)).toBe(false)
	end)

	it("misses a drone 3 studs to the side", function()
		expect(RewindBuffer.rayHitsSphere(origin, swing, Vector3.new(3, 4, -7), HIT_RADIUS)).toBe(false)
	end)

	it("misses a drone behind the player", function()
		expect(RewindBuffer.rayHitsSphere(origin, swing, Vector3.new(0, 4, 5), HIT_RADIUS)).toBe(false)
	end)
end)

describe("RewindBuffer with 250 ms of lag", function()
	-- A 250 ms round trip plus 0.1 s of drawing delay: the player saw the
	-- drone 0.225 s in the past.
	local origin = Vector3.new(0, 4, 0)
	local lag = RewindBuffer.new()
	for i = 0, 30 do
		local t = 50 + i / 30
		RewindBuffer.push(lag, t, Vector3.new(-8 + (t - 50) * DRONE_SPEED, 4, -8))
	end
	local now = 51
	local seen = now - 0.225
	local aimAt = Vector3.new(-8 + (seen - 50) * DRONE_SPEED, 4, -8)
	local aim = (aimAt - origin).Unit * WRENCH_RANGE

	it("misses the drone where it is now", function()
		local current = RewindBuffer.at(lag, now)
		expect(current ~= nil and not RewindBuffer.rayHitsSphere(origin, aim, current, HIT_RADIUS)).toBe(true)
	end)

	it("hits the drone where it was 0.225 s ago", function()
		local rewound = RewindBuffer.at(lag, RewindBuffer.rewindTime(now, seen))
		expect(rewound ~= nil and RewindBuffer.rayHitsSphere(origin, aim, rewound, HIT_RADIUS)).toBe(true)
	end)
end)
