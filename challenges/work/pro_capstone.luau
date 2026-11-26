--!strict
--# selene: allow(unused_variable)

-- Starts from m14-ship.
-- Learner file. Pro capstone: validate a two-week live season config and a
-- blameless season post-mortem checklist.
--
-- Implement the three pure functions below:
--   1. validateSeasonConfig(cfg, maxMultiplier):
--      Checks a two-week live season configuration:
--        - seasonId is a non-empty string
--        - durationDays is between 10 and 21 (inclusive)
--        - eventMultiplier is a finite number in [1, maxMultiplier]
--        - progressionTiers is a table with at least 5 tiers, each strictly
--          increasing in requiredXp (tier 1 > 0)
--        - ftueExperiment has non-empty key, controlValue ~= variantValue,
--          and guardrailMetric is a non-empty string
--        - killSwitchKey is a non-empty string
--      Returns (true, {}) when valid, or (false, reasons) listing every error.
--   2. experimentDecision(controlRate, variantRate, samplePerArm, minSample,
--      guardrailDelta):
--      Returns:
--        "hold"   when samplePerArm < minSample
--        "revert" when guardrailDelta < -0.02 (guardrail dropped by > 2 pp)
--        "ship"   when variantRate - controlRate >= 0.03
--        "keep"   otherwise (too small or negative)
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

export type SeasonConfig = {
	seasonId: string,
	durationDays: number,
	eventMultiplier: number,
	progressionTiers: { number },
	ftueExperiment: {
		key: string,
		controlValue: unknown,
		variantValue: unknown,
		guardrailMetric: string,
	},
	killSwitchKey: string,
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
	controlRate: number,
	variantRate: number,
	samplePerArm: number,
	minSample: number,
	guardrailDelta: number
): string
	return "ship"
end

function ProCapstone.checkPostmortem(report: PostmortemReport): (boolean, { string })
	return true, {}
end

return ProCapstone
