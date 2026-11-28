--!strict

-- The shape of the wrench swing when there is no uploaded animation (m16).
-- It is a pure function of time: how far the wrench is turned, in radians,
-- t seconds into the swing. The swing has three parts: a short wind-up that
-- pulls the wrench back, a fast strike through the target, and a slower
-- return to rest. CombatClient turns the Tool's Grip by this angle each
-- frame, on its own clock, so a hit stop can pause it.

local SwingArc = {}

-- How much of the arc the wind-up pulls back, as a share of the strike.
SwingArc.WINDUP_SHARE = 0.35

export type Timing = {
	windUp: number,
	strike: number,
	recover: number,
}

-- Seconds from the start of the wind-up to the end of the return.
function SwingArc.duration(timing: Timing): number
	return timing.windUp + timing.strike + timing.recover
end

local function lerp(a: number, b: number, alpha: number): number
	return a + (b - a) * alpha
end

-- Rest is 0. The wind-up goes to +WINDUP_SHARE * arc, the strike sweeps to
-- -arc, and the return goes back to 0. After the end it stays 0.
function SwingArc.angle(timing: Timing, arc: number, t: number): number
	if t <= 0 then
		return 0
	end
	if t < timing.windUp then
		return lerp(0, arc * SwingArc.WINDUP_SHARE, t / timing.windUp)
	end
	local struck = t - timing.windUp
	if struck < timing.strike then
		return lerp(arc * SwingArc.WINDUP_SHARE, -arc, struck / timing.strike)
	end
	local returned = struck - timing.strike
	if returned < timing.recover then
		return lerp(-arc, 0, returned / timing.recover)
	end
	return 0
end

return SwingArc
