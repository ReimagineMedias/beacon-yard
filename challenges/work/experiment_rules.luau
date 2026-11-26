--!strict

-- Starts from m14-ship.
-- Learner file. The rules from the experiments-and-alerts lesson. Do not
-- edit experiments-and-alerts.luau.
--
-- An experiment hands the server a value it did not choose, so the server
-- checks it before a price changes. A readout is a set of confidence
-- intervals, so the decision is a rule you write before the results come
-- in. An alert is a threshold that must hold for a number of checks in a
-- row. All of it is plain arithmetic.

local Rules = {}

-- A metric's result: the percent change of the variant against the
-- control, and the bounds of its confidence interval, also in percent.
-- { lift = 2.37, lower = 0.55, upper = 4.19 } means "up 2.37%, somewhere
-- between 0.55% and 4.19%".
export type Interval = {
	lift: number,
	lower: number,
	upper: number,
}

export type Readout = {
	daysRun: number,
	plannedDays: number,
	srm: boolean,
	goal: Interval,
	guardrails: { [string]: Interval },
}

-- The Speed price a player sees. raw is whatever the per-player config
-- returned (it can be nil, a string or NaN). A number is rounded to a
-- whole number of coins and kept between min and max. Anything else is
-- the default.
function Rules.speedPrice(raw: unknown, default: number, min: number, max: number): number
	return raw :: number
end

-- Significant when the interval does not overlap 0: entirely above 0 or
-- entirely below 0. An interval that touches 0 overlaps it.
function Rules.significant(result: Interval): boolean
	return result.lift ~= 0
end

-- The decision, in this order:
--   "restart"         a sample ratio mismatch was flagged
--   "wait"            fewer days run than planned
--   "keep control"    the goal metric is not significant, or significantly down
--   "trade-off", name the goal is significantly up, but a guardrail is
--                     significantly down; name is the first such guardrail
--                     in alphabetical order
--   "ship variant"    the goal is significantly up and no guardrail is
--                     significantly down
function Rules.decide(readout: Readout): (string, string?)
	if readout.goal.lift > 0 then
		return "ship variant", nil
	end
	return "keep control", nil
end

-- A duration is how many checks in a row must break the rule before an
-- alert fires. It is a whole number from 1 to 10, and at least 5 when the
-- granularity is "minute".
function Rules.durationValid(granularity: string, duration: number): boolean
	return duration >= 1
end

-- True when the last `duration` points are all strictly above `above`.
-- Fewer points than the duration is false.
function Rules.alertFires(points: { number }, above: number, duration: number): boolean
	return #points > 0 and points[#points] > above
end

return Rules
