--!strict

-- Starts from m14-ship.
-- Level 3 check for the liveops-calendar lesson: event schedule windows,
-- multiplier clamping against Config limits, overlap detection, QA gates,
-- and pre/post KPI lift math. Pure Luau; reads Config and work/liveops_calendar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: {
	EVENT_DEFAULT_MULTIPLIER: number,
	EVENT_MAX_MULTIPLIER: number,
}

type EventBeat = {
	id: string,
	enabled: boolean,
	startsAt: number?,
	endsAt: number?,
	multiplier: number?,
}

type QaGate = {
	stagedTested: boolean,
	killSwitchKey: string?,
	rollbackPlan: boolean,
	kpiTarget: string?,
}

local Cal = require(script.Parent:WaitForChild("work"):WaitForChild("liveops_calendar")) :: {
	isBeatActive: (beat: EventBeat, now: number) -> boolean,
	resolveMultiplier: (enabled: unknown, rawValue: unknown, defaultMult: number, maxMult: number) -> number,
	hasOverlap: (beats: { EventBeat }) -> boolean,
	qaGateReady: (gate: QaGate) -> (boolean, string),
	kpiLiftPercent: (baseline: number, eventValue: number) -> number?,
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

local function run(ctx: ChallengeCtx?)
	-- 1. Schedule window rules.
	local weekend: EventBeat = { id = "scrap-rush-w3", enabled = true, startsAt = 1000, endsAt = 2000 }
	expect(ctx, "beat_before_start", not Cal.isBeatActive(weekend, 999), "one second before startsAt must be off")
	expect(ctx, "beat_at_start", Cal.isBeatActive(weekend, 1000), "startsAt is inclusive")
	expect(ctx, "beat_inside", Cal.isBeatActive(weekend, 1500), "mid-window must be active")
	expect(ctx, "beat_at_end", not Cal.isBeatActive(weekend, 2000), "endsAt is exclusive")
	expect(
		ctx,
		"beat_disabled",
		not Cal.isBeatActive({ id = "off", enabled = false, startsAt = 1000, endsAt = 2000 }, 1500),
		"a disabled beat stays off even inside its dates"
	)
	expect(
		ctx,
		"beat_inverted",
		not Cal.isBeatActive({ id = "bad", enabled = true, startsAt = 2000, endsAt = 1000 }, 1500),
		"an inverted window (endsAt <= startsAt) must never activate"
	)

	-- 2. Multiplier clamp rules against Beacon Yard's Config bounds.
	local defM = Config.EVENT_DEFAULT_MULTIPLIER
	local maxM = Config.EVENT_MAX_MULTIPLIER
	expect(
		ctx,
		"mult_disabled",
		Cal.resolveMultiplier(false, 3, defM, maxM) == 1 and Cal.resolveMultiplier("true", 3, defM, maxM) == 1,
		"anything other than boolean true must return 1"
	)
	expect(
		ctx,
		"mult_clamped_high",
		Cal.resolveMultiplier(true, 99, defM, maxM) == maxM,
		"values above EVENT_MAX_MULTIPLIER must clamp to max"
	)
	expect(
		ctx,
		"mult_clamped_low",
		Cal.resolveMultiplier(true, 0.25, defM, maxM) == 1,
		"values below 1 must clamp to 1 so an event never lowers payouts"
	)
	expect(
		ctx,
		"mult_nan_inf",
		Cal.resolveMultiplier(true, 0 / 0, defM, maxM) == defM
			and Cal.resolveMultiplier(true, math.huge, defM, maxM) == defM
			and Cal.resolveMultiplier(true, "2", defM, maxM) == defM,
		"NaN, infinity, and non-numbers must fall back to the default multiplier"
	)
	expect(
		ctx,
		"mult_valid",
		Cal.resolveMultiplier(true, 3, defM, maxM) == 3,
		"a valid multiplier inside [1, max] passes through unchanged"
	)

	-- 3. Calendar overlap detection.
	expect(ctx, "overlap_back_to_back", not Cal.hasOverlap({
		{ id = "w1", enabled = true, startsAt = 100, endsAt = 200 },
		{ id = "w2", enabled = true, startsAt = 200, endsAt = 300 },
	}), "back-to-back beats (endsAt == startsAt) must not count as overlapping")
	expect(
		ctx,
		"overlap_detected",
		Cal.hasOverlap({
			{ id = "w1", enabled = true, startsAt = 100, endsAt = 250 },
			{ id = "w2", enabled = true, startsAt = 200, endsAt = 300 },
		}),
		"overlapping enabled beats must return true"
	)
	expect(ctx, "overlap_ignores_disabled", not Cal.hasOverlap({
		{ id = "w1", enabled = true, startsAt = 100, endsAt = 250 },
		{ id = "w2", enabled = false, startsAt = 200, endsAt = 300 },
	}), "disabled beats do not conflict with active ones")

	-- 4. QA gate readiness.
	local okAll, reasonAll = Cal.qaGateReady({
		stagedTested = true,
		killSwitchKey = "scrap_rush",
		rollbackPlan = true,
		kpiTarget = "D7 +3pp",
	})
	expect(ctx, "qa_ready", okAll == true and reasonAll == "ready", "a complete gate must return true, ready")
	local okStage, reasonStage = Cal.qaGateReady({
		stagedTested = false,
		killSwitchKey = "scrap_rush",
		rollbackPlan = true,
		kpiTarget = "D7 +3pp",
	})
	expect(
		ctx,
		"qa_missing_staging",
		okStage == false and reasonStage == "staging",
		"untested staging must fail with staging"
	)
	local okKill, reasonKill = Cal.qaGateReady({
		stagedTested = true,
		killSwitchKey = "",
		rollbackPlan = true,
		kpiTarget = "D7 +3pp",
	})
	expect(
		ctx,
		"qa_missing_kill_switch",
		okKill == false and reasonKill == "kill_switch",
		"blank killSwitchKey must fail with kill_switch"
	)
	local okRoll, reasonRoll = Cal.qaGateReady({
		stagedTested = true,
		killSwitchKey = "scrap_rush",
		rollbackPlan = false,
		kpiTarget = "D7 +3pp",
	})
	expect(
		ctx,
		"qa_missing_rollback",
		okRoll == false and reasonRoll == "rollback",
		"missing rollbackPlan must fail with rollback"
	)
	local okKpi, reasonKpi = Cal.qaGateReady({
		stagedTested = true,
		killSwitchKey = "scrap_rush",
		rollbackPlan = true,
		kpiTarget = "",
	})
	expect(ctx, "qa_missing_kpi", okKpi == false and reasonKpi == "kpi", "blank kpiTarget must fail with kpi")

	-- 5. KPI lift calculation.
	local lift = Cal.kpiLiftPercent(20, 25)
	expect(ctx, "kpi_lift_positive", lift ~= nil and math.abs(lift - 25) < 1e-6, "20 -> 25 is a +25% lift")
	expect(
		ctx,
		"kpi_lift_zero_base",
		Cal.kpiLiftPercent(0, 10) == nil and Cal.kpiLiftPercent(-5, 10) == nil,
		"non-positive baseline must return nil instead of infinity"
	)

	print("TEST SUITE DONE")
end

return {
	name = "liveops-calendar",
	milestone = "m14-ship",
	run = run,
}
