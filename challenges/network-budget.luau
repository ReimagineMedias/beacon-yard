--!strict

-- Starts from m14-ship.
-- Level 3 check for the network budget lesson. Not part of the default
-- suite. It reads the learner file work/drone_packet.luau: a bit-packed
-- drone snapshot for an UnreliableRemoteEvent, and the client-side
-- interpolation that draws the drone between two snapshots.
-- Pure buffer and math calls, so it runs from the command bar in Edit or
-- Play. The stock file writes 15 bytes a drone and never interpolates.

type Drone = {
	id: number,
	x: number,
	y: number,
	z: number,
	yaw: number,
	stunned: boolean,
}

type Snapshot = {
	t: number,
	x: number,
	z: number,
	yaw: number,
}

type DronePacket = {
	RANGE: number,
	STEP: number,
	Y_STEP: number,
	pack: (seq: number, drones: { Drone }) -> buffer,
	unpack: (b: buffer) -> (number, { Drone }),
	lerpYaw: (a: number, b: number, t: number) -> number,
	interpolate: (snapshots: { Snapshot }, renderTime: number) -> Snapshot?,
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local function expect(ctx: ChallengeCtx?, name: string, ok: boolean, reason: string)
	if ctx ~= nil and ctx.expect ~= nil then
		ctx.expect(name, ok, reason)
		return
	end
	if ok then
		print("TEST PASS " .. name)
	else
		print("TEST FAIL " .. name .. ": " .. reason)
	end
end

-- Smallest difference between two angles in degrees.
local function angleGap(a: number, b: number): number
	local d = (a - b) % 360
	return math.min(d, 360 - d)
end

local function sameDrone(a: Drone, b: Drone?, P: DronePacket): boolean
	if b == nil then
		return false
	end
	return a.id == b.id
		and math.abs(a.x - b.x) <= P.STEP / 2 + 1e-6
		and math.abs(a.z - b.z) <= P.STEP / 2 + 1e-6
		and math.abs(a.y - b.y) <= P.Y_STEP / 2 + 1e-6
		and angleGap(a.yaw, b.yaw) <= 360 / 256 / 2 + 1e-6
		and a.stunned == b.stunned
end

local function check(P: DronePacket, ctx: ChallengeCtx?)
	-- The drone hovers at y = 4 (DroneService HOVER_Y) and spawns at (0, 4, 18).
	local one: { Drone } = { { id = 1, x = 0, y = 4, z = 18, yaw = 90, stunned = false } }
	local okPack, packet = pcall(P.pack, 7, one)
	expect(
		ctx,
		"size_one",
		okPack and buffer.len(packet) <= 10,
		"one drone should fit in 10 bytes: 24 header bits plus 50 drone bits"
	)

	local forty: { Drone } = {}
	for i = 1, 40 do
		local angle = i * 9
		table.insert(forty, {
			id = i,
			x = math.round(math.cos(math.rad(angle)) * 120 * 16) / 16,
			y = 4,
			z = math.round(math.sin(math.rad(angle)) * 120 * 16) / 16,
			yaw = angle % 360,
			stunned = i % 5 == 0,
		})
	end
	local okForty, big = pcall(P.pack, 65535, forty)
	expect(
		ctx,
		"size_forty",
		okForty and buffer.len(big) <= 253,
		"forty drones should fit in 253 bytes, well under the 1000-byte unreliable limit"
	)

	local okRead, seq, back = pcall(function()
		return P.unpack(big)
	end)
	local allSame = okRead and #back == 40
	if allSame then
		for i = 1, 40 do
			if not sameDrone(forty[i], back[i], P) then
				allSame = false
				break
			end
		end
	end
	expect(ctx, "round_trip", allSame, "unpack(pack(drones)) must give back every drone within half a step")
	expect(ctx, "seq_kept", okRead and seq == 65535, "the sequence number 65535 did not survive the round trip")

	local okWrap, wrapSeq = pcall(function()
		local s = P.unpack(P.pack(65536 + 3, one))
		return s
	end)
	expect(
		ctx,
		"seq_wraps",
		okWrap and wrapSeq == 3,
		"a sequence number past 65535 should wrap to 0, so 65539 reads as 3"
	)

	local edge: { Drone } = {
		{ id = 63, x = -300, y = 90, z = 300, yaw = 359.9, stunned = true },
		{ id = 0, x = -17.53, y = 0, z = 0.02, yaw = 0, stunned = false },
	}
	local okEdge, _, edgeBack = pcall(function()
		return P.unpack(P.pack(1, edge))
	end)
	local clamped = okEdge
		and edgeBack[1] ~= nil
		and edgeBack[1].x <= -P.RANGE + P.STEP
		and edgeBack[1].z >= P.RANGE - 2 * P.STEP
		and edgeBack[1].y >= 63
		and edgeBack[1].id == 63
		and edgeBack[1].stunned == true
	expect(
		ctx,
		"clamp_edges",
		clamped,
		"a drone outside the range should sit on the nearest edge, not wrap to the other side"
	)
	expect(
		ctx,
		"negative_small",
		okEdge and sameDrone(edge[2], edgeBack[2], P),
		"x = -17.53 and z = 0.02 should come back within half a step"
	)

	expect(ctx, "yaw_short_way", angleGap(P.lerpYaw(350, 10, 0.5), 0) < 1e-6, "halfway from 350 to 10 is 0, not 180")
	expect(ctx, "yaw_plain", math.abs(P.lerpYaw(90, 180, 0.25) - 112.5) < 1e-6, "a quarter of 90 to 180 is 112.5")
	local back10 = P.lerpYaw(10, 350, 0.5)
	expect(
		ctx,
		"yaw_range",
		back10 >= 0 and back10 < 360 and angleGap(back10, 0) < 1e-6,
		"lerpYaw should return 0 to 360"
	)

	local snaps: { Snapshot } = {
		{ t = 10.0, x = 0, z = 18, yaw = 350 },
		{ t = 10.1, x = 1.2, z = 18, yaw = 10 },
		{ t = 10.2, x = 2.4, z = 18, yaw = 30 },
	}
	local mid = P.interpolate(snaps, 10.05)
	expect(
		ctx,
		"interp_mid",
		mid ~= nil and math.abs(mid.x - 0.6) < 1e-6 and angleGap(mid.yaw, 0) < 1e-6,
		"at t = 10.05 the drone is halfway between the first two snapshots: x 0.6, yaw 0"
	)
	local later = P.interpolate(snaps, 10.15)
	expect(
		ctx,
		"interp_second_pair",
		later ~= nil and math.abs(later.x - 1.8) < 1e-6 and math.abs(later.yaw - 20) < 1e-6,
		"at t = 10.15 use the second and third snapshots: x 1.8, yaw 20"
	)
	local early = P.interpolate(snaps, 9.5)
	local late = P.interpolate(snaps, 11)
	expect(
		ctx,
		"interp_hold",
		early ~= nil and early.x == 0 and late ~= nil and late.x == 2.4,
		"before the first snapshot hold the first, after the last hold the last"
	)
	expect(ctx, "interp_empty", P.interpolate({}, 10) == nil, "no snapshots means nothing to draw")
end

local function run(ctx: ChallengeCtx?)
	local work = script.Parent:WaitForChild("work"):WaitForChild("drone_packet")
	local P = require(work) :: DronePacket
	check(P, ctx)
	print("TEST SUITE DONE")
end

return {
	name = "network-budget",
	milestone = "m14-ship",
	run = run,
	check = check,
}
