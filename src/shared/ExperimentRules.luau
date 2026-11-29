--!strict

-- When an A/B experiment may be called, and what the call is (m17).
-- Two numbers come from the data: the goal metric (the FTUE finish rate)
-- and a guardrail (Day 1 retention). Each is the difference between the
-- variant and the control in percentage points, with a 95% interval.
-- Rules, in this order:
--   hold    before the decision date, or while a group is smaller than minN;
--   revert  when the guardrail's best case is worse than -2 points;
--   ship    when the goal's worst case is still above 0;
--   keep    otherwise: the variant did not clearly win, so change nothing.
-- Peeking early is how a lucky day becomes a false winner, so hold comes
-- first. The season war-game and the pro capstone both use this module.

export type Interval = {
	diff: number,
	low: number,
	high: number,
}

-- All decide needs from an interval.
export type Bounds = {
	low: number,
	high: number,
}

export type Decision = "hold" | "revert" | "ship" | "keep"

local ExperimentRules = {}

-- The guardrail may not fall by more than this many points.
ExperimentRules.GUARDRAIL_FLOOR = -2
-- The z score of a 95% interval.
ExperimentRules.Z95 = 1.96

-- The variant (B) minus the control (A), in points, from success counts.
-- Normal approximation: diff plus or minus z times the standard error.
function ExperimentRules.ci(successesA: number, nA: number, successesB: number, nB: number, z: number?): Interval
	if nA <= 0 or nB <= 0 then
		return { diff = 0, low = -100, high = 100 }
	end
	local pA = successesA / nA
	local pB = successesB / nB
	local standardError = math.sqrt(pA * (1 - pA) / nA + pB * (1 - pB) / nB)
	local diff = (pB - pA) * 100
	local margin = (z or ExperimentRules.Z95) * standardError * 100
	return { diff = diff, low = diff - margin, high = diff + margin }
end

function ExperimentRules.decide(
	n: number,
	minN: number,
	goalCi: Bounds,
	guardCi: Bounds,
	beforeDecisionDate: boolean
): Decision
	if beforeDecisionDate or n < minN then
		return "hold"
	end
	if guardCi.high < ExperimentRules.GUARDRAIL_FLOOR then
		return "revert"
	end
	if goalCi.low > 0 then
		return "ship"
	end
	return "keep"
end

return ExperimentRules
