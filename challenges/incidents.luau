--!strict

-- Starts from m14-ship.
-- Level 3 check for the incidents lesson: config-driven shop kill switch that
-- disables purchases within one config read, severity triage, version-based
-- rollback rule, and safe Friday 5 PM recovery order. Pure Luau.

type Impact = {
	dataCorruption: boolean?,
	joinBlocked: boolean?,
	economyExploit: boolean?,
	purchasesBroken: boolean?,
	degradedFeature: boolean?,
	crashRate: number?,
}

local Ops = require(script.Parent:WaitForChild("work"):WaitForChild("incident_ops")) :: {
	isShopEnabled: (configValue: unknown) -> boolean,
	classifySeverity: (impact: Impact) -> string,
	shouldRollback: (
		prevVersion: number,
		newVersion: number,
		baselineErrorRate: number,
		newErrorRate: number
	) -> boolean,
	validateRecoveryPlan: (steps: { string }) -> (boolean, string),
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
	-- 1. Shop kill switch reacts within one config read.
	expect(
		ctx,
		"kill_switch_off",
		Ops.isShopEnabled(false) == false,
		"shop_enabled == false must disable the shop on the very next read"
	)
	expect(ctx, "kill_switch_on", Ops.isShopEnabled(true) == true, "shop_enabled == true keeps the shop open")
	expect(
		ctx,
		"kill_switch_nil_default",
		Ops.isShopEnabled(nil) == true,
		"when ConfigService is unavailable (nil), the shop defaults to open"
	)
	expect(
		ctx,
		"kill_switch_strict_bool",
		Ops.isShopEnabled("false") == true and Ops.isShopEnabled(0) == true,
		"only explicit boolean false turns the kill switch on"
	)

	-- 2. Severity triage (SEV-1 to SEV-4).
	expect(
		ctx,
		"sev1_corruption",
		Ops.classifySeverity({ dataCorruption = true }) == "SEV-1",
		"data corruption is SEV-1"
	)
	expect(
		ctx,
		"sev1_exploit",
		Ops.classifySeverity({ economyExploit = true }) == "SEV-1",
		"an active economy exploit is SEV-1"
	)
	expect(
		ctx,
		"sev2_purchases",
		Ops.classifySeverity({ purchasesBroken = true }) == "SEV-2",
		"broken purchases without corruption are SEV-2"
	)
	expect(ctx, "sev2_crash_spike", Ops.classifySeverity({ crashRate = 0.06 }) == "SEV-2", "a 6% crash rate is SEV-2")
	expect(
		ctx,
		"sev3_degraded",
		Ops.classifySeverity({ degradedFeature = true, crashRate = 0.005 }) == "SEV-3",
		"a degraded non-critical feature is SEV-3"
	)
	expect(
		ctx,
		"sev4_minor",
		Ops.classifySeverity({ crashRate = 0.002 }) == "SEV-4",
		"low impact with minimal crashes is SEV-4"
	)

	-- 3. Version-scoped rollback trigger.
	expect(
		ctx,
		"rollback_spike",
		Ops.shouldRollback(41, 42, 0.005, 0.03) == true,
		"version 42 with 6x baseline errors (>= 2%) should trigger rollback"
	)
	expect(
		ctx,
		"rollback_same_version",
		Ops.shouldRollback(42, 42, 0.005, 0.05) == false,
		"do not roll back when version did not advance"
	)
	expect(
		ctx,
		"rollback_small_noise",
		Ops.shouldRollback(41, 42, 0.001, 0.005) == false,
		"0.5% error rate is below the 2% floor"
	)
	expect(
		ctx,
		"rollback_not_3x",
		Ops.shouldRollback(41, 42, 0.015, 0.03) == false,
		"2x baseline is below the 3x spike threshold"
	)

	-- 4. Friday 5 PM recovery order. A restore needs the affected players
	-- scoped and out of session; drained servers are not enough, because a
	-- session lock belongs to the player, not to a server version.
	local okGood, whyGood = Ops.validateRecoveryPlan({
		"kill_switch",
		"rollback_or_fix",
		"scope_affected",
		"delayed_restart",
		"kick_affected",
		"merge_restore",
		"postmortem",
	})
	expect(ctx, "plan_safe", okGood == true and whyGood == "safe", "ordered safe plan must pass")

	local okHard = Ops.validateRecoveryPlan({
		"hard_restart_first",
		"kill_switch",
		"rollback_or_fix",
		"scope_affected",
		"delayed_restart",
		"kick_affected",
		"merge_restore",
		"postmortem",
	})
	expect(ctx, "plan_rejects_hard_restart", okHard == false, "hard restarting first must fail")

	local okEarlyRestore = Ops.validateRecoveryPlan({
		"kill_switch",
		"rollback_or_fix",
		"scope_affected",
		"kick_affected",
		"merge_restore",
		"delayed_restart",
		"postmortem",
	})
	expect(
		ctx,
		"plan_rejects_early_restore",
		okEarlyRestore == false,
		"restoring before the delayed restart lets live sessions overwrite data"
	)

	local okLateKill = Ops.validateRecoveryPlan({
		"rollback_or_fix",
		"scope_affected",
		"delayed_restart",
		"kill_switch",
		"kick_affected",
		"merge_restore",
		"postmortem",
	})
	expect(
		ctx,
		"plan_rejects_late_kill",
		okLateKill == false,
		"the kill switch must fire before restarting servers so the bleed stops immediately"
	)

	local okMissingPost = Ops.validateRecoveryPlan({
		"kill_switch",
		"rollback_or_fix",
		"scope_affected",
		"delayed_restart",
		"kick_affected",
		"merge_restore",
	})
	expect(ctx, "plan_requires_postmortem", okMissingPost == false, "a recovery plan must include a postmortem")

	local okNoScope = Ops.validateRecoveryPlan({
		"kill_switch",
		"rollback_or_fix",
		"delayed_restart",
		"kick_affected",
		"merge_restore",
		"postmortem",
	})
	local okLateScope = Ops.validateRecoveryPlan({
		"kill_switch",
		"rollback_or_fix",
		"delayed_restart",
		"kick_affected",
		"merge_restore",
		"scope_affected",
		"postmortem",
	})
	expect(
		ctx,
		"plan_requires_scope_first",
		okNoScope == false and okLateScope == false,
		"find who was affected (scope_affected) before the restore, or the restore misses players"
	)

	local okNoOut = Ops.validateRecoveryPlan({
		"kill_switch",
		"rollback_or_fix",
		"scope_affected",
		"delayed_restart",
		"merge_restore",
		"postmortem",
	})
	local okLateOut = Ops.validateRecoveryPlan({
		"kill_switch",
		"rollback_or_fix",
		"scope_affected",
		"delayed_restart",
		"merge_restore",
		"kick_affected",
		"postmortem",
	})
	expect(
		ctx,
		"plan_rejects_restore_in_session",
		okNoOut == false and okLateOut == false,
		"a restore needs the affected players out of session first, not just drained servers"
	)

	print("TEST SUITE DONE")
end

return {
	name = "incidents",
	milestone = "m14-ship",
	run = run,
}
