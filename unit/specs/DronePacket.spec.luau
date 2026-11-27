--!strict

-- A drone packet is a 24 bit header plus 50 bits a drone. These specs pack
-- and unpack drones, check the size, the clamping and the seq wrap, and the
-- short-way yaw blend and snapshot interpolation.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local DronePacket = require(ReplicatedStorage.Shared.DronePacket)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local function drone(id: number, x: number, y: number, z: number, yaw: number, stunned: boolean): DronePacket.Drone
	return { id = id, x = x, y = y, z = z, yaw = yaw, stunned = stunned }
end

local function angleGap(a: number, b: number): number
	local d = (a - b) % 360
	return math.min(d, 360 - d)
end

describe("DronePacket constants", function()
	it("keeps the layout numbers", function()
		expect(DronePacket.RANGE).toBe(256)
		expect(DronePacket.STEP).toBe(1 / 16)
		expect(DronePacket.Y_MAX).toBe(64)
		expect(DronePacket.Y_STEP).toBe(1 / 8)
		expect(DronePacket.MAX_DRONES).toBe(63)
	end)

	it("measures x and z from the origin", function()
		expect(DronePacket.YARD_CENTER).toBe(Vector3.zero)
	end)
end)

describe("DronePacket.byteSize", function()
	it("is 3 bytes for an empty packet", function()
		expect(DronePacket.byteSize(0)).toBe(3)
	end)

	it("rounds 74 bits up to 10 bytes for one drone", function()
		expect(DronePacket.byteSize(1)).toBe(10)
	end)

	it("is 253 bytes for forty drones", function()
		expect(DronePacket.byteSize(40)).toBe(253)
	end)

	it("stops growing at MAX_DRONES", function()
		expect(DronePacket.byteSize(100)).toBe(DronePacket.byteSize(63))
	end)

	it("matches the buffer pack makes", function()
		local drones = {}
		for i = 1, 7 do
			table.insert(drones, drone(i, 0, 4, 0, 0, false))
		end
		expect(buffer.len(DronePacket.pack(1, drones))).toBe(DronePacket.byteSize(7))
	end)
end)

describe("DronePacket.pack and unpack", function()
	it("fits one drone in 10 bytes", function()
		local b = DronePacket.pack(7, { drone(1, 0, 4, 18, 90, false) })
		expect(buffer.len(b)).toBeLessThanOrEqual(10)
	end)

	it("round trips forty drones within half a step", function()
		local drones = {}
		for i = 1, 40 do
			local angle = i * 9
			table.insert(
				drones,
				drone(
					i,
					math.round(math.cos(math.rad(angle)) * 120 * 16) / 16,
					4,
					math.round(math.sin(math.rad(angle)) * 120 * 16) / 16,
					angle % 360,
					i % 5 == 0
				)
			)
		end
		local b = DronePacket.pack(65535, drones)
		expect(buffer.len(b)).toBeLessThanOrEqual(253)
		local seq, back = DronePacket.unpack(b)
		expect(seq).toBe(65535)
		expect(back).toHaveLength(40)
		for i = 1, 40 do
			expect(back[i].id).toBe(drones[i].id)
			expect(math.abs(back[i].x - drones[i].x)).toBeLessThanOrEqual(DronePacket.STEP / 2 + 1e-6)
			expect(math.abs(back[i].z - drones[i].z)).toBeLessThanOrEqual(DronePacket.STEP / 2 + 1e-6)
			expect(math.abs(back[i].y - drones[i].y)).toBeLessThanOrEqual(DronePacket.Y_STEP / 2 + 1e-6)
			expect(angleGap(back[i].yaw, drones[i].yaw)).toBeLessThanOrEqual(360 / 256 / 2 + 1e-6)
			expect(back[i].stunned).toBe(drones[i].stunned)
		end
	end)

	it("wraps a sequence number past 65535", function()
		local seq = DronePacket.unpack(DronePacket.pack(65536 + 3, {}))
		expect(seq).toBe(3)
	end)

	it("keeps the drone order and count", function()
		local _, back = DronePacket.unpack(DronePacket.pack(0, {
			drone(5, 1, 1, 1, 0, false),
			drone(2, 2, 2, 2, 0, true),
		}))
		expect(back).toHaveLength(2)
		expect(back[1].id).toBe(5)
		expect(back[2].id).toBe(2)
	end)

	it("clamps values outside the range to the nearest edge", function()
		local _, back = DronePacket.unpack(DronePacket.pack(1, {
			drone(63, -300, 90, 300, 359.9, true),
			drone(0, 300, -5, -300, 0, false),
		}))
		expect(back[1].x).toBe(-DronePacket.RANGE)
		expect(back[1].z).toBeCloseTo(DronePacket.RANGE - DronePacket.STEP, 5)
		expect(back[1].y).toBeGreaterThanOrEqual(63)
		expect(back[1].id).toBe(63)
		expect(back[1].stunned).toBe(true)
		expect(back[2].x).toBeCloseTo(DronePacket.RANGE - DronePacket.STEP, 5)
		expect(back[2].z).toBe(-DronePacket.RANGE)
		expect(back[2].y).toBe(0)
	end)

	it("clamps an id above 63", function()
		local _, back = DronePacket.unpack(DronePacket.pack(1, { drone(200, 0, 0, 0, 0, false) }))
		expect(back[1].id).toBe(63)
	end)

	it("keeps small negative values close", function()
		local _, back = DronePacket.unpack(DronePacket.pack(1, { drone(0, -17.53, 0, 0.02, 0, false) }))
		expect(math.abs(back[1].x - -17.53)).toBeLessThanOrEqual(DronePacket.STEP / 2 + 1e-6)
		expect(math.abs(back[1].z - 0.02)).toBeLessThanOrEqual(DronePacket.STEP / 2 + 1e-6)
	end)

	it("writes at most MAX_DRONES drones", function()
		local drones = {}
		for i = 1, 70 do
			table.insert(drones, drone(i % 64, 0, 0, 0, 0, false))
		end
		local _, back = DronePacket.unpack(DronePacket.pack(1, drones))
		expect(back).toHaveLength(63)
	end)

	it("wraps yaw into 0 to 360", function()
		local _, back = DronePacket.unpack(DronePacket.pack(1, { drone(0, 0, 0, 0, -90, false) }))
		expect(back[1].yaw).toBeCloseTo(270, 5)
	end)
end)

describe("DronePacket.lerpYaw", function()
	it("goes the short way round", function()
		expect(angleGap(DronePacket.lerpYaw(350, 10, 0.5), 0)).toBeLessThan(1e-6)
	end)

	it("blends a plain case", function()
		expect(DronePacket.lerpYaw(90, 180, 0.25)).toBeCloseTo(112.5, 5)
	end)

	it("returns 0 to 360", function()
		local result = DronePacket.lerpYaw(10, 350, 0.5)
		expect(result).toBeGreaterThanOrEqual(0)
		expect(result).toBeLessThan(360)
	end)

	it("returns the ends at 0 and 1", function()
		expect(DronePacket.lerpYaw(30, 200, 0)).toBeCloseTo(30, 5)
		expect(DronePacket.lerpYaw(30, 200, 1)).toBeCloseTo(200, 5)
	end)
end)

describe("DronePacket.interpolate", function()
	local snaps: { DronePacket.Snapshot } = {
		{ t = 10.0, x = 0, z = 18, yaw = 350 },
		{ t = 10.1, x = 1.2, z = 18, yaw = 10 },
		{ t = 10.2, x = 2.4, z = 18, yaw = 30 },
	}

	it("blends the first pair", function()
		local mid = DronePacket.interpolate(snaps, 10.05)
		expect(mid).never.toBeNil()
		if mid then
			expect(mid.x).toBeCloseTo(0.6, 5)
			expect(angleGap(mid.yaw, 0)).toBeLessThan(1e-6)
		end
	end)

	it("blends the second pair", function()
		local later = DronePacket.interpolate(snaps, 10.15)
		expect(later).never.toBeNil()
		if later then
			expect(later.x).toBeCloseTo(1.8, 5)
			expect(later.yaw).toBeCloseTo(20, 5)
		end
	end)

	it("holds the first before it and the last after it", function()
		local early = DronePacket.interpolate(snaps, 9.5)
		local late = DronePacket.interpolate(snaps, 11)
		expect(early).never.toBeNil()
		expect(late).never.toBeNil()
		if early and late then
			expect(early.x).toBe(0)
			expect(late.x).toBe(2.4)
		end
	end)

	it("returns nil with no snapshots", function()
		expect(DronePacket.interpolate({}, 10)).toBeNil()
	end)
end)
