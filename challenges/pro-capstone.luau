--!strict

-- Starts from m14-ship.
-- Level 3 check for the pro-capstone lesson: validates a two-week live season
-- config against Config.EVENT_MAX_MULTIPLIER, evaluates an FTUE experiment
-- with a retention guardrail, and verifies a blameless post-mortem checklist.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: {
	EVENT_MAX_MULTIPLIER: number,
}

type SeasonConfig = {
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
		controlRate: number,
		variantRate: number,
		samplePerArm: number,
		minSample: number,
		guardrailDelta: number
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
		seasonId = "s01-scrap-rush",
		durationDays = 14,
		eventMultiplier = 2,
		progressionTiers = { 100, 250, 500, 900, 1500 },
		ftueExperiment = {
			key = "ftue_beam_hint",
			controlValue = "beacon_only",
			variantValue = "pad_then_beacon",
			guardrailMetric = "d1_retention",
		},
		killSwitchKey = "season_s01_enabled",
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
	expect(ctx, "season_duration_short", okDur == false, "durationDays outside 10..21 must fail")

	local badTiers = validSeason()
	badTiers.progressionTiers = { 100, 250, 250, 600, 900 }
	local okTiers = Cap.validateSeasonConfig(badTiers, maxM)
	expect(ctx, "season_tiers_non_increasing", okTiers == false, "progression tiers must strictly increase")

	local badExp = validSeason()
	badExp.ftueExperiment.variantValue = badExp.ftueExperiment.controlValue
	local okExp = Cap.validateSeasonConfig(badExp, maxM)
	expect(ctx, "season_exp_same_arm", okExp == false, "experiment control and variant values must differ")

	local badKill = validSeason()
	badKill.killSwitchKey = ""
	local okKill = Cap.validateSeasonConfig(badKill, maxM)
	expect(ctx, "season_missing_kill", okKill == false, "season must declare a killSwitchKey")

	-- 2. Experiment decision with guardrail.
	expect(
		ctx,
		"exp_hold_low_sample",
		Cap.experimentDecision(0.30, 0.45, 120, 500, 0.01) == "hold",
		"do not call a winner below minSample"
	)
	expect(
		ctx,
		"exp_revert_guardrail",
		Cap.experimentDecision(0.30, 0.45, 800, 500, -0.03) == "revert",
		"revert when the retention guardrail drops more than 2 percentage points"
	)
	expect(
		ctx,
		"exp_ship_winner",
		Cap.experimentDecision(0.30, 0.35, 800, 500, 0.00) == "ship",
		"ship when lift is >= 3 pp with enough sample and safe guardrail"
	)
	expect(
		ctx,
		"exp_keep_flat",
		Cap.experimentDecision(0.30, 0.31, 800, 500, 0.00) == "keep",
		"keep control when lift is under 3 pp"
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
	milestone = "m14-ship",
	run = run,
}
