--!strict
--# selene: allow(unused_variable)

-- Starts from m17-live-season.
-- Learner file. Pro capstone, part 1: Season 2 on m17 (season id "s02", its
-- beats in season.json, its track in seasonTrack.json, one progression
-- lever, one FTUE arm). `lune run scripts/lune/check-data` checks the data
-- (no beat inside an experiment, a season of at least 14 days) and this
-- test checks the config and the decision rule.
--
-- Implement the three pure functions below:
--   1. validateSeasonConfig(cfg, maxMultiplier):
--      Checks a live season configuration:
--        - seasonId is a non-empty string
--        - durationDays is a finite number from 1 to 60, and at least 14
--          whenever ftueExperiment is set (a Roblox experiment runs 14 to
--          60 days, so a season that holds one needs 14)
--        - eventMultiplier is a finite number in [1, maxMultiplier]
--        - progressionTiers is a table with at least 5 tiers, each strictly
--          increasing in requiredXp (tier 1 > 0)
--        - when ftueExperiment is set: non-empty key, controlValue ~=
--          variantValue, and guardrailMetric is a non-empty string
--        - killSwitchKey is a non-empty string
--      Returns (true, {}) when valid, or (false, reasons) listing every error.
--   2. experimentDecision(samplePerArm, minSample, goalCi, guardCi,
--      beforeDecisionDate):
--      goalCi and guardCi are { low, high }, the confidence interval of the
--      change in percentage points (what the Roblox experiment dashboard
--      shows). Returns:
--        "hold"   before the decision date (beforeDecisionDate == true) or
--                 while samplePerArm < minSample
--        "revert" when guardCi.high < -2 (the guardrail is surely worse
--                 than -2 points)
--        "ship"   when goalCi.low > 0 (significantly positive) and the
--                 guardrail is not surely bad
--        "keep"   otherwise (no change, not significant)
--   3. checkPostmortem(report):
--      Checks a written season post-mortem checklist:
--        - title, period, summary are non-empty strings
--        - baselineD1, seasonD1, baselineArpdau, seasonArpdau are finite numbers >= 0
--        - timeline has at least 3 dated entries
--        - actionItems has at least 2 entries, each with owner and dueDate
--        - blameless is true and summary does not contain blaming phrases
--          ("fault of", "blamed", "stupid mistake") case-insensitively
--      Returns (true, {}) or (false, reasons).
-- Do not edit challenges/pro-capstone.luau.

export type Experiment = {
	key: string,
	controlValue: unknown,
	variantValue: unknown,
	guardrailMetric: string,
}

export type SeasonConfig = {
	seasonId: string,
	durationDays: number,
	eventMultiplier: number,
	progressionTiers: { number },
	ftueExperiment: Experiment?,
	killSwitchKey: string,
}

-- A confidence interval for a change, in percentage points.
export type Interval = {
	low: number,
	high: number,
}

export type ActionItem = {
	task: string,
	owner: string,
	dueDate: string,
}

export type PostmortemReport = {
	title: string,
	period: string,
	summary: string,
	baselineD1: number,
	seasonD1: number,
	baselineArpdau: number,
	seasonArpdau: number,
	timeline: { string },
	actionItems: { ActionItem },
	blameless: boolean,
}

local ProCapstone = {}

function ProCapstone.validateSeasonConfig(cfg: SeasonConfig, maxMultiplier: number): (boolean, { string })
	return true, {}
end

function ProCapstone.experimentDecision(
	samplePerArm: number,
	minSample: number,
	goalCi: Interval,
	guardCi: Interval,
	beforeDecisionDate: boolean?
): string
	return "ship"
end

function ProCapstone.checkPostmortem(report: PostmortemReport): (boolean, { string })
	return true, {}
end

return ProCapstone
