--!strict

-- A drone moves ten times a second, and sending a full CFrame for each move
-- is wasteful. This module packs the drone state into a few bits instead.
-- The packet has a 24 bit header (sequence 16, count 8), then 50 bits per
-- drone: id 6, x 13, z 13, y 9, yaw 8, stunned 1. Forty drones fit in 253
-- bytes. Quantizing means turning a number into a whole count of steps, so
-- x and z are 1/16 stud steps from -RANGE to RANGE, and y is 1/8 stud steps.
-- A value outside the range is clamped to the nearest edge, never wrapped.
-- The client keeps the last few snapshots and draws the drone slightly in
-- the past, blending the two snapshots around that time (interpolate).
-- Yaw blends the short way round, so 350 to 10 degrees passes through 0.

-- selene 0.x does not know buffer.readbits and buffer.writebits yet.
--# selene: allow(incorrect_standard_library_use)

local DronePacket = {}

DronePacket.RANGE = 256
DronePacket.STEP = 1 / 16
DronePacket.Y_MAX = 64
DronePacket.Y_STEP = 1 / 8
DronePacket.MAX_DRONES = 63

-- The point x and z are measured from. A caller subtracts it from a world
-- position before pack and adds it back after unpack. pack and unpack
-- themselves store the numbers they are given.
DronePacket.YARD_CENTER = Vector3.zero

export type Drone = {
	id: number,
	x: number,
	y: number,
	z: number,
	yaw: number,
	stunned: boolean,
}

export type Snapshot = {
	t: number,
	x: number,
	z: number,
	yaw: number,
}

local HEADER_BITS = 24
local DRONE_BITS = 50
local XZ_MAX = 2 ^ 13 - 1
local Y_MAX_Q = 2 ^ 9 - 1

local function quantize(value: number, low: number, step: number, maxQ: number): number
	return math.clamp(math.round((value - low) / step), 0, maxQ)
end

-- The bytes pack uses for count drones (at most MAX_DRONES are written).
function DronePacket.byteSize(count: number): number
	local used = math.clamp(count, 0, DronePacket.MAX_DRONES)
	return math.ceil((HEADER_BITS + DRONE_BITS * used) / 8)
end

-- Packs a sequence number (0 to 65535, wraps) and up to MAX_DRONES drones.
function DronePacket.pack(seq: number, drones: { Drone }): buffer
	local count = math.min(#drones, DronePacket.MAX_DRONES)
	local b = buffer.create(DronePacket.byteSize(count))
	buffer.writebits(b, 0, 16, seq % 65536)
	buffer.writebits(b, 16, 8, count)
	local at = HEADER_BITS
	for i = 1, count do
		local d = drones[i]
		buffer.writebits(b, at, 6, math.clamp(d.id, 0, 63))
		buffer.writebits(b, at + 6, 13, quantize(d.x, -DronePacket.RANGE, DronePacket.STEP, XZ_MAX))
		buffer.writebits(b, at + 19, 13, quantize(d.z, -DronePacket.RANGE, DronePacket.STEP, XZ_MAX))
		buffer.writebits(b, at + 32, 9, quantize(d.y, 0, DronePacket.Y_STEP, Y_MAX_Q))
		buffer.writebits(b, at + 41, 8, math.round((d.yaw % 360) / 360 * 256) % 256)
		buffer.writebits(b, at + 49, 1, if d.stunned then 1 else 0)
		at += DRONE_BITS
	end
	return b
end

-- Reads what pack wrote: the sequence number and the drones, in order.
function DronePacket.unpack(b: buffer): (number, { Drone })
	local seq = buffer.readbits(b, 0, 16)
	local count = buffer.readbits(b, 16, 8)
	local drones: { Drone } = {}
	local at = HEADER_BITS
	for _ = 1, count do
		table.insert(drones, {
			id = buffer.readbits(b, at, 6),
			x = buffer.readbits(b, at + 6, 13) * DronePacket.STEP - DronePacket.RANGE,
			z = buffer.readbits(b, at + 19, 13) * DronePacket.STEP - DronePacket.RANGE,
			y = buffer.readbits(b, at + 32, 9) * DronePacket.Y_STEP,
			yaw = buffer.readbits(b, at + 41, 8) / 256 * 360,
			stunned = buffer.readbits(b, at + 49, 1) == 1,
		})
		at += DRONE_BITS
	end
	return seq, drones
end

-- The angle a fraction t of the way from a to b, in degrees 0 to 360, the
-- short way round. 350 to 10 passes through 0, not through 180.
function DronePacket.lerpYaw(a: number, b: number, t: number): number
	local delta = (b - a + 180) % 360 - 180
	return (a + delta * t) % 360
end

-- Where to draw the drone at renderTime, from snapshots sorted by t.
-- Between two snapshots, blend them. Before the first or after the last,
-- hold that snapshot (no guessing ahead). Returns nil with no snapshots.
function DronePacket.interpolate(snapshots: { Snapshot }, renderTime: number): Snapshot?
	local first, last = snapshots[1], snapshots[#snapshots]
	if first == nil then
		return nil
	end
	if renderTime <= first.t then
		return first
	end
	if renderTime >= last.t then
		return last
	end
	for i = 1, #snapshots - 1 do
		local a, b = snapshots[i], snapshots[i + 1]
		if renderTime >= a.t and renderTime < b.t then
			local alpha = (renderTime - a.t) / (b.t - a.t)
			return {
				t = renderTime,
				x = a.x + (b.x - a.x) * alpha,
				z = a.z + (b.z - a.z) * alpha,
				yaw = DronePacket.lerpYaw(a.yaw, b.yaw, alpha),
			}
		end
	end
	return last
end

return DronePacket
