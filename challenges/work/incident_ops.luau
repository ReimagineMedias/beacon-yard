--!strict
--# selene: allow(unused_variable)

-- Starts from m14-ship.
-- Learner file. Production incident response rules: a config-driven shop kill
-- switch, severity triage, rollback trigger, and recovery-order validation.
--
-- Implement the four pure functions below:
--   1. isShopEnabled: reads the raw value of the "shop_enabled" Experience
--      Config. Explicit boolean false disables the shop immediately within one
--      config read. Missing (nil) or boolean true leaves the shop open so a
--      ConfigService outage does not lock out normal play. Non-boolean junk
--      also fails safe to true unless it is the string "false" (still keep it
--      strict: only boolean false turns the shop off).
--   2. classifySeverity: maps an incident impact summary to "SEV-1", "SEV-2",
--      "SEV-3", or "SEV-4":
--        SEV-1: dataCorruption == true or joinBlocked == true or economyExploit == true
--        SEV-2: purchasesBroken == true or crashRate >= 0.05
--        SEV-3: degradedFeature == true or crashRate >= 0.01
--        SEV-4: anything smaller
--   3. shouldRollback: returns true when newVersion > prevVersion and
--      newErrorRate >= baselineErrorRate * 3 and newErrorRate >= 0.02.
--   4. validateRecoveryPlan: checks an ordered list of action tokens from the
--      Friday 5 PM outage drill. A safe plan must:
--        - include "kill_switch", "rollback_or_fix", "scope_affected",
--          "delayed_restart", "kick_affected", "merge_restore",
--          and "postmortem"
--        - run "kill_switch" before "delayed_restart"
--        - run "rollback_or_fix" before "delayed_restart"
--        - run "scope_affected" before "merge_restore" (find who was hit
--          first, or the restore misses players)
--        - run "delayed_restart" before "merge_restore", and
--          "kick_affected" before "merge_restore" (a drained
--          server version is not enough: a session lock belongs to the
--          player, who rejoins a new server and saves over the restore)
--        - never contain "hard_restart_first" or "overwrite_active_session"
--      Returns (true, "safe") or (false, reason).
-- Do not edit challenges/incidents.luau.

export type Impact = {
	dataCorruption: boolean?,
	joinBlocked: boolean?,
	economyExploit: boolean?,
	purchasesBroken: boolean?,
	degradedFeature: boolean?,
	crashRate: number?,
}

local IncidentOps = {}

function IncidentOps.isShopEnabled(configValue: unknown): boolean
	return true
end

function IncidentOps.classifySeverity(impact: Impact): string
	return "SEV-3"
end

function IncidentOps.shouldRollback(
	prevVersion: number,
	newVersion: number,
	baselineErrorRate: number,
	newErrorRate: number
): boolean
	return false
end

function IncidentOps.validateRecoveryPlan(steps: { string }): (boolean, string)
	return true, "safe"
end

return IncidentOps
