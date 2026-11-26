# Network budget, Level 3: a packed drone stream

Starts from `m14-ship`.

Show this after you have tried. Edit only `challenges/work/drone_packet.luau`. The check is `challenges/network-budget.luau`; run it from the command bar in Edit or Play:

```lua
require(game.ReplicatedStorage.GameTests.challenges["network-budget"]).run(nil)
```

What the stock file gets wrong:

- `pack` writes three four-byte floats, an id and a heading: 15 bytes a drone, and no header, so `unpack` cannot know the sequence number or how many drones follow.
- `lerpYaw` blends the numbers, so halfway from 350 to 10 degrees is 180: the drone spins the long way round.
- `interpolate` returns the newest snapshot, which is the same as no interpolation.

The layout is 24 header bits (sequence 16, count 8) and 50 bits a drone (id 6, x 13, z 13, y 9, yaw 8, stunned 1). One drone is 74 bits, which rounds up to 10 bytes. Forty drones are 2,024 bits, 253 bytes. At 10 packets a second that is about 2.5 KB/s for each player, and one packet stays far under the 1,000-byte limit of an UnreliableRemoteEvent.

Quantize means "turn a number into a whole step count". x = -17.53 with steps of 1/16 from -256 is `round((-17.53 + 256) * 16) = 3816`; reading it back gives `3816 / 16 - 256 = -17.5`, 0.03 studs off, under half a step. Clamp before you write, or 300 studs would wrap to the far side of the yard.

```lua
local DronePacket = {}

DronePacket.RANGE = 256
DronePacket.STEP = 1 / 16
DronePacket.Y_MAX = 64
DronePacket.Y_STEP = 1 / 8
DronePacket.MAX_DRONES = 63

export type Drone = { id: number, x: number, y: number, z: number, yaw: number, stunned: boolean }
export type Snapshot = { t: number, x: number, z: number, yaw: number }

local HEADER_BITS = 24
local DRONE_BITS = 50
local XZ_MAX = 2 ^ 13 - 1 -- 8191
local Y_MAX_Q = 2 ^ 9 - 1 -- 511

local function quantize(value: number, low: number, step: number, maxQ: number): number
	return math.clamp(math.round((value - low) / step), 0, maxQ)
end

function DronePacket.pack(seq: number, drones: { Drone }): buffer
	local count = math.min(#drones, DronePacket.MAX_DRONES)
	local b = buffer.create(math.ceil((HEADER_BITS + DRONE_BITS * count) / 8))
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

function DronePacket.lerpYaw(a: number, b: number, t: number): number
	local delta = (b - a + 180) % 360 - 180
	return (a + delta * t) % 360
end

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
```

`(b - a + 180) % 360 - 180` turns any difference into the short way round, from -180 to 180. Luau's `%` always returns a value with the sign of the divisor, so it works for negative differences too.

Passes: `size_one`, `size_forty`, `round_trip`, `seq_kept`, `seq_wraps`, `clamp_edges`, `negative_small`, `yaw_short_way`, `yaw_plain`, `yaw_range`, `interp_mid`, `interp_second_pair`, `interp_hold`, `interp_empty`.
