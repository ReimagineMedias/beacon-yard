--!strict

-- Pure game-feel rules for Beacon Yard's wrench hits.
-- It turns one server reply into a client feedback plan: hit confirm,
-- hit stop, camera shake, damage text and a layered clang.
-- Only a server-confirmed hit fires feedback, and each hit id fires once.
-- Reduced motion drops the shake and hit stop but keeps the text and sound.
-- It also gives the shake decay curve and a pitch jitter for the clang.
-- This is the finished version of the game-feel challenge.

local Feel = {}

Feel.DEFAULT_HITSTOP_SECONDS = 0.06
Feel.MAX_HITSTOP_SECONDS = 0.1
Feel.SHAKE_DECAY = 18

export type ServerHitResult = {
	outcome: "hit" | "miss" | "rejected",
	hitId: number,
	damage: number,
	target: "Drone" | "Crawler" | nil,
}

export type FeedbackPlan = {
	playConfirm: boolean,
	hitStopSeconds: number,
	shakeAmplitude: number,
	damageText: string?,
	playLayeredClang: boolean,
}

export type ConfirmTracker = {
	seen: { [number]: boolean },
}

function Feel.newTracker(): ConfirmTracker
	return { seen = {} }
end

local function emptyPlan(): FeedbackPlan
	return {
		playConfirm = false,
		hitStopSeconds = 0,
		shakeAmplitude = 0,
		damageText = nil,
		playLayeredClang = false,
	}
end

function Feel.planHitFeedback(tracker: ConfirmTracker, result: ServerHitResult, reducedMotion: boolean): FeedbackPlan
	if result.outcome ~= "hit" or result.damage <= 0 then
		return emptyPlan()
	end
	if tracker.seen[result.hitId] then
		return emptyPlan()
	end
	tracker.seen[result.hitId] = true

	local hitStop = if reducedMotion then 0 else math.clamp(Feel.DEFAULT_HITSTOP_SECONDS, 0, Feel.MAX_HITSTOP_SECONDS)
	local baseShake = if result.target == "Drone" then 0.45 else 0.3
	local shake = if reducedMotion then 0 else baseShake

	return {
		playConfirm = true,
		hitStopSeconds = hitStop,
		shakeAmplitude = shake,
		damageText = "-" .. tostring(math.floor(result.damage)),
		playLayeredClang = true,
	}
end

function Feel.shakeEnvelope(amplitude: number, elapsedSeconds: number, reducedMotion: boolean): number
	if reducedMotion or amplitude <= 0 or elapsedSeconds < 0 then
		return 0
	end
	return amplitude * math.exp(-Feel.SHAKE_DECAY * elapsedSeconds)
end

function Feel.jitterPitch(basePitch: number, spread: number, unitRoll: number): number
	local u = math.clamp(unitRoll, 0, 1)
	local offset = (u * 2 - 1) * spread
	return basePitch * (1 + offset)
end

return Feel
