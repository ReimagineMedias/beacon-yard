--!strict
--# selene: allow(unused_variable)

-- Starts from m14-ship.
-- Learner file. Pure game-feel rules for Beacon Yard's server-confirmed
-- wrench hits, hit stop, reduced-motion camera shake and sound layering.
-- Do not edit game-feel.luau.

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

-- Decides what client impact feedback to fire for one server CombatService
-- reply. Rules:
--   - Only outcome == "hit" with damage > 0 fires feedback; "miss" and
--     "rejected" always return playConfirm = false (and 0/nil/false for rest).
--   - Each hitId fires at most once per tracker (duplicates return no feedback).
--   - hitStopSeconds is DEFAULT_HITSTOP_SECONDS (0.06), clamped to [0, MAX_HITSTOP_SECONDS],
--     or 0 when reducedMotion is true.
--   - shakeAmplitude is 0 when reducedMotion is true, else 0.45 for Drone and 0.3 for Crawler (0.3 default).
--   - damageText is "-" .. tostring(math.floor(result.damage)) (kept on under reducedMotion so hit confirm stays clear).
--   - playLayeredClang is true on any confirmed hit (even under reducedMotion).
function Feel.planHitFeedback(tracker: ConfirmTracker, result: ServerHitResult, reducedMotion: boolean): FeedbackPlan
	return {
		playConfirm = true,
		hitStopSeconds = 0.25,
		shakeAmplitude = 1,
		damageText = nil,
		playLayeredClang = false,
	}
end

-- Exponentially damped shake envelope: amplitude * math.exp(-decay * t).
-- Returns 0 when reducedMotion is true, amplitude <= 0, or t < 0.
function Feel.shakeEnvelope(amplitude: number, elapsedSeconds: number, reducedMotion: boolean): number
	return amplitude
end

-- Returns a pitch multiplier inside [base * (1 - spread), base * (1 + spread)]
-- given a normalized roll u in [0, 1] (0 = lowest, 0.5 = base, 1 = highest).
-- Clamps u to [0, 1].
function Feel.jitterPitch(basePitch: number, spread: number, unitRoll: number): number
	return basePitch
end

return Feel
