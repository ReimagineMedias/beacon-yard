--!strict

-- Starts from m17-live-season.
-- Level 3 check for the pro-capstone lesson (Season 2 on m17): validates a
-- live season config against Config.EVENT_MAX_MULTIPLIER (an FTUE experiment
-- needs a season of 14 to 60 days), decides an FTUE experiment from the
-- confidence intervals a Roblox experiment reports (hold, revert, ship or
-- keep), and verifies a blameless post-mortem checklist.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: {
	EVENT_MAX_MULTIPLIER: number,
}

type Experiment = {
	key: string,
	controlValue: unknown,
	variantValue: unknown,
	guardrailMetric: string,
}

type SeasonConfig = {
	seasonId: string,
	durationDays: number,
	eventMultiplier: number,
	progressionTiers: { number },
	ftueExperiment: Experiment?,
	killSwitchKey: string,
}

-- A confidence interval for a change, in percentage points.
type Interval = {
	low: number,
	high: number,
}

type ActionItem = {
	task: string,
	owner: string,
	dueDate: string,
}

type PostmortemReport = {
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

local Cap = require(script.Parent:WaitForChild("work"):WaitForChild("pro_capstone")) :: {
	validateSeasonConfig: (cfg: SeasonConfig, maxMultiplier: number) -> (boolean, { string }),
	experimentDecision: (
		samplePerArm: number,
		minSample: number,
		goalCi: Interval,
		guardCi: Interval,
		beforeDecisionDate: boolean?
	) -> string,
	checkPostmortem: (report: PostmortemReport) -> (boolean, { string }),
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

local function validSeason(): SeasonConfig
	return {
		seasonId = "s02",
		durationDays = 14,
		eventMultiplier = 2,
		progressionTiers = { 100, 250, 500, 900, 1500 },
		ftueExperiment = {
			key = "ftue_beam_hint",
			controlValue = "pad_then_beacon",
			variantValue = "beacon_only",
			guardrailMetric = "d1_retention",
		},
		killSwitchKey = "season_s02_enabled",
	}
end

local function validReport(): PostmortemReport
	return {
		title = "Season 1 Scrap Rush Review",
		period = "2026-11-01 to 2026-11-15",
		summary = "Event lifted D1 by 4 pp; one price config rollback resolved in 8 minutes.",
		baselineD1 = 0.22,
		seasonD1 = 0.26,
		baselineArpdau = 1.4,
		seasonArpdau = 1.85,
		timeline = {
			"2026-11-01: Staged and published s01 config",
			"2026-11-06: Rolled back shop multiplier spike via kill switch",
			"2026-11-15: Closed season and exported cohort metrics",
		},
		actionItems = {
			{ task = "Add CI clamp check on season JSON", owner = "engineering", dueDate = "2026-11-20" },
			{ task = "Pre-stage reward icon assets 5 days early", owner = "production", dueDate = "2026-11-22" },
		},
		blameless = true,
	}
end

local function run(ctx: ChallengeCtx?)
	local maxM = Config.EVENT_MAX_MULTIPLIER

	-- 1. Season configuration checks.
	local okGood, errsGood = Cap.validateSeasonConfig(validSeason(), maxM)
	expect(ctx, "season_valid", okGood == true and #errsGood == 0, "a valid 14-day season config must pass")

	local badMult = validSeason()
	badMult.eventMultiplier = maxM + 1
	local okMult = Cap.validateSeasonConfig(badMult, maxM)
	expect(ctx, "season_mult_over_max", okMult == false, "eventMultiplier above Config.EVENT_MAX_MULTIPLIER must fail")

	local badDur = validSeason()
	badDur.durationDays = 3
	local okDur = Cap.validateSeasonConfig(badDur, maxM)
	expect(ctx, "season_duration_short", okDur == false, "a 3-day season with an FTUE experiment must fail")

	-- A Roblox experiment runs 14 to 60 days, so a season that holds one
	-- needs at least 14.
	local almost = validSeason()
	almost.durationDays = 13
	local okAlmost = Cap.validateSeasonConfig(almost, maxM)
	expect(
		ctx,
		"season_duration_13_with_experiment",
		okAlmost == false,
		"13 days is too short for an FTUE experiment (14 days is the least)"
	)

	local tooLong = validSeason()
	tooLong.durationDays = 61
	local okLong = Cap.validateSeasonConfig(tooLong, maxM)
	expect(ctx, "season_duration_over_60", okLong == false, "durationDays above 60 must fail")

	local noExperiment = validSeason()
	noExperiment.ftueExperiment = nil
	noExperiment.durationDays = 10
	local okNoExperiment = Cap.validateSeasonConfig(noExperiment, maxM)
	expect(
		ctx,
		"season_short_without_experiment",
		okNoExperiment == true,
		"a 10-day season with no FTUE experiment is allowed"
	)

	local badTiers = validSeason()
	badTiers.progressionTiers = { 100, 250, 250, 600, 900 }
	local okTiers = Cap.validateSeasonConfig(badTiers, maxM)
	expect(ctx, "season_tiers_non_increasing", okTiers == false, "progression tiers must strictly increase")

	local badExp = validSeason()
	local experiment = badExp.ftueExperiment :: Experiment
	experiment.variantValue = experiment.controlValue
	local okExp = Cap.validateSeasonConfig(badExp, maxM)
	expect(ctx, "season_exp_same_arm", okExp == false, "experiment control and variant values must differ")

	local badKill = validSeason()
	badKill.killSwitchKey = ""
	local okKill = Cap.validateSeasonConfig(badKill, maxM)
	expect(ctx, "season_missing_kill", okKill == false, "season must declare a killSwitchKey")

	-- 2. Experiment decision from confidence intervals (percentage points of
	-- change, as the Roblox experiment dashboard reports them).
	local clearWin: Interval = { low = 1.5, high = 6 }
	local noise: Interval = { low = -1, high = 4 }
	local safeGuard: Interval = { low = -1, high = 1 }
	expect(
		ctx,
		"exp_hold_low_sample",
		Cap.experimentDecision(120, 500, clearWin, safeGuard) == "hold",
		"do not call a winner below minSample"
	)
	expect(
		ctx,
		"exp_hold_before_decision_date",
		Cap.experimentDecision(800, 500, clearWin, { low = -6, high = -3 }, true) == "hold",
		"do not act before the decision date, even on a bad guardrail"
	)
	expect(
		ctx,
		"exp_revert_guardrail",
		Cap.experimentDecision(800, 500, clearWin, { low = -6, high = -3 }) == "revert",
		"revert when the guardrail interval sits wholly below -2 points"
	)
	expect(
		ctx,
		"exp_guardrail_not_surely_bad",
		Cap.experimentDecision(800, 500, clearWin, { low = -5, high = 1 }) == "ship",
		"a guardrail interval that reaches above -2 is not surely bad, so a clear win ships"
	)
	expect(
		ctx,
		"exp_guardrail_edge",
		Cap.experimentDecision(800, 500, noise, { low = -5, high = -2 }) == "keep",
		"a guardrail interval ending exactly at -2 is not wholly below it: no revert"
	)
	expect(
		ctx,
		"exp_ship_winner",
		Cap.experimentDecision(800, 500, clearWin, safeGuard, false) == "ship",
		"ship when the goal interval is wholly above 0 and the guardrail is not surely bad"
	)
	expect(
		ctx,
		"exp_keep_not_significant",
		Cap.experimentDecision(800, 500, noise, safeGuard) == "keep",
		"keep control when the goal interval includes 0"
	)
	expect(
		ctx,
		"exp_keep_negative",
		Cap.experimentDecision(800, 500, { low = -4, high = -1 }, safeGuard) == "keep",
		"keep control when the goal metric is significantly worse and the guardrail is fine"
	)

	-- 3. Post-mortem checklist checks.
	local okRep, errsRep = Cap.checkPostmortem(validReport())
	expect(ctx, "postmortem_valid", okRep == true and #errsRep == 0, "a complete blameless post-mortem must pass")

	local shortTime = validReport()
	shortTime.timeline = { "Day 1: launched" }
	local okTime = Cap.checkPostmortem(shortTime)
	expect(ctx, "postmortem_short_timeline", okTime == false, "timeline needs at least 3 dated entries")

	local noOwner = validReport()
	noOwner.actionItems = {
		{ task = "Fix it", owner = "", dueDate = "2026-11-20" },
		{ task = "Test it", owner = "qa", dueDate = "2026-11-22" },
	}
	local okOwner = Cap.checkPostmortem(noOwner)
	expect(ctx, "postmortem_missing_owner", okOwner == false, "every action item needs an owner and dueDate")

	local blaming = validReport()
	blaming.summary = "The outage was the fault of the designer who made a stupid mistake."
	local okBlame = Cap.checkPostmortem(blaming)
	expect(ctx, "postmortem_blaming_text", okBlame == false, "blaming phrases must fail the blameless check")

	print("TEST SUITE DONE")
end

return {
	name = "pro-capstone",
	milestone = "m17-live-season",
	run = run,
}
