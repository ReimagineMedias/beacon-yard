--!strict

-- Starts from m14-ship.
-- Level 3 check for the game-feel lesson. Reads only work/feel_rules.luau:
-- hit-confirm feedback fires once per confirmed hit, never on miss/rejected
-- or duplicate hitId, respects Accessibility.reducedMotion() for shake and
-- hit stop while keeping damage text and layered audio, and clamps shake and
-- pitch spread.

type ServerHitResult = {
	outcome: "hit" | "miss" | "rejected",
	hitId: number,
	damage: number,
	target: "Drone" | "Crawler" | nil,
}

type FeedbackPlan = {
	playConfirm: boolean,
	hitStopSeconds: number,
	shakeAmplitude: number,
	damageText: string?,
	playLayeredClang: boolean,
}

type ConfirmTracker = {
	seen: { [number]: boolean },
}

local Feel = require(script.Parent:WaitForChild("work"):WaitForChild("feel_rules")) :: {
	DEFAULT_HITSTOP_SECONDS: number,
	MAX_HITSTOP_SECONDS: number,
	SHAKE_DECAY: number,
	newTracker: () -> ConfirmTracker,
	planHitFeedback: (tracker: ConfirmTracker, result: ServerHitResult, reducedMotion: boolean) -> FeedbackPlan,
	shakeEnvelope: (amplitude: number, elapsedSeconds: number, reducedMotion: boolean) -> number,
	jitterPitch: (basePitch: number, spread: number, unitRoll: number) -> number,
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

local function approx(a: number, b: number): boolean
	return math.abs(a - b) < 1e-4
end

local function run(ctx: ChallengeCtx?)
	local tracker = Feel.newTracker()

	local rejected =
		Feel.planHitFeedback(tracker, { outcome = "rejected", hitId = 1, damage = 34, target = "Drone" }, false)
	expect(
		ctx,
		"no_feedback_on_rejected",
		not rejected.playConfirm
			and rejected.hitStopSeconds == 0
			and rejected.shakeAmplitude == 0
			and rejected.damageText == nil
			and not rejected.playLayeredClang,
		"a rejected swing fires no hit confirm, hit stop, shake, text or clang"
	)

	local missed = Feel.planHitFeedback(tracker, { outcome = "miss", hitId = 2, damage = 0, target = nil }, false)
	expect(
		ctx,
		"no_feedback_on_miss",
		not missed.playConfirm and missed.hitStopSeconds == 0 and missed.shakeAmplitude == 0,
		"a missed swing fires no hit-confirm feedback"
	)

	local droneHit =
		Feel.planHitFeedback(tracker, { outcome = "hit", hitId = 10, damage = 34, target = "Drone" }, false)
	expect(
		ctx,
		"confirmed_drone_hit",
		droneHit.playConfirm
			and approx(droneHit.hitStopSeconds, Feel.DEFAULT_HITSTOP_SECONDS)
			and droneHit.hitStopSeconds <= Feel.MAX_HITSTOP_SECONDS
			and approx(droneHit.shakeAmplitude, 0.45)
			and droneHit.damageText == "-34"
			and droneHit.playLayeredClang,
		"a confirmed Drone hit triggers 60 ms hit stop, 0.45 shake, -34 text and layered clang"
	)

	local dup = Feel.planHitFeedback(tracker, { outcome = "hit", hitId = 10, damage = 34, target = "Drone" }, false)
	expect(
		ctx,
		"no_duplicate_hit_feedback",
		not dup.playConfirm and dup.hitStopSeconds == 0 and dup.shakeAmplitude == 0 and not dup.playLayeredClang,
		"the same hitId never fires feedback twice"
	)

	local crawlerHit =
		Feel.planHitFeedback(tracker, { outcome = "hit", hitId = 11, damage = 34, target = "Crawler" }, false)
	expect(
		ctx,
		"confirmed_crawler_hit",
		crawlerHit.playConfirm and approx(crawlerHit.shakeAmplitude, 0.3) and crawlerHit.damageText == "-34",
		"a confirmed Crawler hit uses the lighter 0.3 shake and -34 text"
	)

	local reducedHit =
		Feel.planHitFeedback(tracker, { outcome = "hit", hitId = 12, damage = 34, target = "Drone" }, true)
	expect(
		ctx,
		"reduced_motion_keeps_confirm_drops_shake",
		reducedHit.playConfirm
			and reducedHit.hitStopSeconds == 0
			and reducedHit.shakeAmplitude == 0
			and reducedHit.damageText == "-34"
			and reducedHit.playLayeredClang,
		"under reduced motion, shake and hit stop drop to 0 while damage text and layered clang remain"
	)

	local e0 = Feel.shakeEnvelope(0.45, 0, false)
	local eMid = Feel.shakeEnvelope(0.45, 0.1, false)
	local eReduced = Feel.shakeEnvelope(0.45, 0.05, true)
	local eNeg = Feel.shakeEnvelope(0.45, -0.1, false)
	expect(
		ctx,
		"shake_envelope_decays_and_respects_reduced",
		approx(e0, 0.45) and eMid > 0 and eMid < e0 and eReduced == 0 and eNeg == 0,
		"shakeEnvelope decays smoothly from amplitude at t=0 and returns 0 when reducedMotion is on or t < 0"
	)

	local pLow = Feel.jitterPitch(0.8, 0.08, 0)
	local pMid = Feel.jitterPitch(0.8, 0.08, 0.5)
	local pHigh = Feel.jitterPitch(0.8, 0.08, 1)
	local pClamp = Feel.jitterPitch(0.8, 0.08, 5)
	expect(
		ctx,
		"jitter_pitch_bounds",
		approx(pLow, 0.8 * 0.92) and approx(pMid, 0.8) and approx(pHigh, 0.8 * 1.08) and approx(pClamp, pHigh),
		"jitterPitch maps [0, 1] across base * (1 +/- spread) and clamps out-of-range rolls"
	)

	print("TEST SUITE DONE")
end

return {
	name = "game-feel",
	milestone = "m14-ship",
	run = run,
}
