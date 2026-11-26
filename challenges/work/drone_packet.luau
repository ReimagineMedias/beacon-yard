--!strict

-- Starts from m14-ship.
-- Learner file for the network budget challenge. DroneService moves the
-- drone with PivotTo on every Heartbeat, and that CFrame replicates to every
-- client every frame. The fix sends a small packet ten times a second over an
-- UnreliableRemoteEvent, and each client draws the drone 0.1 s in the past,
-- between the two snapshots it already has.
--
-- Packet layout, written with buffer.writebits, lowest bit first:
--   header  seq 16 bits, count 8 bits
--   drone   id 6, x 13, z 13, y 9, yaw 8, stunned 1   (50 bits)
-- x and z are studs from the yard centre, -RANGE to RANGE in steps of
-- STEP. y is 0 to Y_MAX in steps of Y_STEP. yaw is degrees, 256 steps.
-- Values outside the range are clamped to the nearest edge, never wrapped.
--
-- Do not edit network-budget.luau.

local DronePacket = {}

DronePacket.RANGE = 256
DronePacket.STEP = 1 / 16
DronePacket.Y_MAX = 64
DronePacket.Y_STEP = 1 / 8
DronePacket.MAX_DRONES = 63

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

-- Packs a sequence number (0 to 65535, wraps) and up to MAX_DRONES drones.
-- The stock version writes four-byte floats, 15 bytes a drone, and forgets
-- the header. Use buffer.writebits.
function DronePacket.pack(seq: number, drones: { Drone }): buffer
	local b = buffer.create(#drones * 15)
	for i, d in drones do
		local at = (i - 1) * 15
		buffer.writeu8(b, at, d.id)
		buffer.writef32(b, at + 1, d.x)
		buffer.writef32(b, at + 5, d.y)
		buffer.writef32(b, at + 9, d.z)
		buffer.writeu16(b, at + 13, d.yaw)
	end
	return b
end

-- Reads what pack wrote: the sequence number and the drones, in order.
function DronePacket.unpack(b: buffer): (number, { Drone })
	return 0, {}
end

-- The angle a fraction t of the way from a to b, in degrees 0 to 360, the
-- short way round. 350 to 10 passes through 0, not through 180.
function DronePacket.lerpYaw(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- Where to draw the drone at renderTime, from snapshots sorted by t.
-- Between two snapshots, blend them. Before the first or after the last,
-- hold that snapshot (no guessing ahead). Returns nil with no snapshots.
function DronePacket.interpolate(snapshots: { Snapshot }, renderTime: number): Snapshot?
	return snapshots[#snapshots]
end

return DronePacket
