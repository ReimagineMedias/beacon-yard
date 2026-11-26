--!strict

-- Starts from m14-ship.
-- Level 3 check for the server authority lesson. Not part of the default
-- suite. It reads the learner file work/rewind_buffer.luau: a short
-- position history per target, a clamped rewind time, and a ray-against-
-- sphere hit test, so CombatService can judge a swing against where the
-- target was when the player saw it. Numbers come from the game: the drone
-- moves at DRONE_SPEED 12 and the wrench reaches WRENCH_RANGE 14.
-- Pure Vector3 maths, so it runs from the command bar in Edit or Play.

type Sample = { t: number, position: Vector3 }
type History = { samples: { Sample } }

type RewindBuffer = {
	HISTORY_SECONDS: number,
	MAX_REWIND: number,
	new: () -> History,
	push: (history: History, t: number, position: Vector3) -> (),
	at: (history: History, t: number) -> Vector3?,
	rewindTime: (now: number, claimed: unknown) -> number,
	rayHitsSphere: (origin: Vector3, offset: Vector3, center: Vector3, radius: number) -> boolean,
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

local DRONE_SPEED = 12
local WRENCH_RANGE = 14
local HIT_RADIUS = 2

local function near(a: Vector3?, b: Vector3): boolean
	return a ~= nil and (a - b).Magnitude < 1e-6
end

local function check(R: RewindBuffer, ctx: ChallengeCtx?)
	-- The drone flies east along x at DRONE_SPEED, sampled ten times a second.
	local h = R.new()
	for i = 0, 15 do
		local t = i / 10
		R.push(h, t, Vector3.new(t * DRONE_SPEED, 4, 0))
	end
	expect(
		ctx,
		"at_between",
		near(R.at(h, 1.25), Vector3.new(15, 4, 0)),
		"at t = 1.25 the drone was halfway between the 1.2 and 1.3 samples: x = 15"
	)
	expect(ctx, "at_exact", near(R.at(h, 1.0), Vector3.new(12, 4, 0)), "at t = 1.0 the drone was at x = 12")
	expect(
		ctx,
		"at_newest",
		near(R.at(h, 2.0), Vector3.new(18, 4, 0)),
		"after the newest sample, answer the newest position"
	)
	expect(
		ctx,
		"at_trimmed",
		near(R.at(h, 0.1), Vector3.new(6, 4, 0)),
		"samples older than 1 s before the newest are gone, so t = 0.1 answers the oldest kept sample (t = 0.5, x = 6)"
	)
	expect(ctx, "at_empty", R.at(R.new(), 1) == nil, "an empty history has no position")

	local long = R.new()
	for i = 0, 600 do
		R.push(long, i / 60, Vector3.new(i, 0, 0))
	end
	expect(
		ctx,
		"bounded",
		#long.samples <= 62,
		"60 samples a second for 10 s must keep about one second (61 samples), not " .. #long.samples
	)

	expect(ctx, "rewind_inside", math.abs(R.rewindTime(100, 99.8) - 99.8) < 1e-9, "a claim 0.2 s back is allowed")
	expect(
		ctx,
		"rewind_clamped",
		math.abs(R.rewindTime(100, 98) - 99.5) < 1e-9,
		"a claim 2 s back is clamped to MAX_REWIND: 99.5"
	)
	expect(ctx, "rewind_future", R.rewindTime(100, 101) == 100, "a claim from the future is clamped to now")
	expect(ctx, "rewind_nan", R.rewindTime(100, 0 / 0) == 100, "a NaN claim means now")
	expect(ctx, "rewind_type", R.rewindTime(100, "99.9") == 100, "a claim that is not a number means now")
	expect(ctx, "rewind_inf", R.rewindTime(100, -math.huge) == 100, "an infinite claim means now")

	local origin = Vector3.new(0, 4, 0)
	local swing = Vector3.new(0, 0, -WRENCH_RANGE)
	expect(
		ctx,
		"ray_hit",
		R.rayHitsSphere(origin, swing, Vector3.new(0, 4, -10), HIT_RADIUS),
		"a drone 10 studs straight ahead is hit"
	)
	expect(
		ctx,
		"ray_mid_offset",
		R.rayHitsSphere(origin, swing, Vector3.new(1.5, 4, -6), HIT_RADIUS),
		"a drone 1.5 studs to the side of the middle of the swing is hit"
	)
	expect(
		ctx,
		"ray_too_far",
		not R.rayHitsSphere(origin, swing, Vector3.new(0, 4, -17), HIT_RADIUS),
		"a drone 17 studs ahead is out of a 14-stud swing"
	)
	expect(
		ctx,
		"ray_side",
		not R.rayHitsSphere(origin, swing, Vector3.new(3, 4, -7), HIT_RADIUS),
		"a drone 3 studs to the side is missed"
	)
	expect(
		ctx,
		"ray_behind",
		not R.rayHitsSphere(origin, swing, Vector3.new(0, 4, 5), HIT_RADIUS),
		"a drone behind the player is missed"
	)

	-- 250 ms round trip plus 0.1 s of interpolation: the player saw the drone
	-- 0.225 s in the past. The drone flies east at 12 studs a second.
	local lag = R.new()
	for i = 0, 30 do
		local t = 50 + i / 30
		R.push(lag, t, Vector3.new(-8 + (t - 50) * DRONE_SPEED, 4, -8))
	end
	local now = 51
	local seen = now - 0.225
	local aimAt = Vector3.new(-8 + (seen - 50) * DRONE_SPEED, 4, -8)
	local aim = (aimAt - origin).Unit * WRENCH_RANGE
	local current = R.at(lag, now)
	local rewound = R.at(lag, R.rewindTime(now, seen))
	expect(
		ctx,
		"lag_now_misses",
		current ~= nil and not R.rayHitsSphere(origin, aim, current, HIT_RADIUS),
		"against the drone's position now, the lagged swing should miss"
	)
	expect(
		ctx,
		"lag_rewound_hits",
		rewound ~= nil and R.rayHitsSphere(origin, aim, rewound, HIT_RADIUS),
		"against where the drone was 0.225 s ago, the same swing should hit"
	)
end

local function run(ctx: ChallengeCtx?)
	local work = script.Parent:WaitForChild("work"):WaitForChild("rewind_buffer")
	local R = require(work) :: RewindBuffer
	check(R, ctx)
	print("TEST SUITE DONE")
end

return {
	name = "server-authority",
	milestone = "m14-ship",
	run = run,
	check = check,
}
