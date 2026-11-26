# Incidents level 3: kill switch, triage and safe recovery

Starts from `m14-ship`.

The check is `challenges/incidents.luau`. You edit `challenges/work/incident_ops.luau`. Run it from the server command bar in Edit or Play:

```lua
game.ServerScriptService.RunGameTests:Invoke("incidents", "incidents-kill-switch")
```

What the stock file gets wrong, and what the test expects:

- `isShopEnabled` always returns `true`. Return `false` when `configValue == false` (strict boolean check) so a single published Experience Config flip stops bad shop prices within one snapshot refresh, while `nil`, `true`, or malformed values keep the shop open on a normal day.
- `classifySeverity` always returns `"SEV-3"`. Check the four tiers from highest to lowest: `SEV-1` (data corruption, joins blocked, or active economy exploit), `SEV-2` (purchases broken or `crashRate >= 0.05`), `SEV-3` (degraded feature or `crashRate >= 0.01`), otherwise `SEV-4`.
- `shouldRollback` always returns `false`. Return `true` only when `newVersion > prevVersion`, `newErrorRate >= baselineErrorRate * 3`, and `newErrorRate >= 0.02`.
- `validateRecoveryPlan` always says safe. Reject `"hard_restart_first"` and `"overwrite_active_session"`, require all seven steps (`"kill_switch"`, `"rollback_or_fix"`, `"scope_affected"`, `"delayed_restart"`, `"kick_affected"`, `"merge_restore"`, `"postmortem"`), and verify `"kill_switch"` and `"rollback_or_fix"` both precede `"delayed_restart"`, and that `"scope_affected"`, `"delayed_restart"` and `"kick_affected"` all precede `"merge_restore"`. Drained servers are not enough for a restore: a ProfileStore session lock belongs to the player, so a player who rejoins a new server holds the profile again and saves over the restore. Scope first, then have the players out of session (kick them with a message), then restore.

## Sketch

`challenges/work/incident_ops.luau`

```lua
function IncidentOps.isShopEnabled(configValue: unknown): boolean
	return configValue ~= false
end

function IncidentOps.classifySeverity(impact: Impact): string
	local crash = impact.crashRate or 0
	if impact.dataCorruption == true or impact.joinBlocked == true or impact.economyExploit == true then
		return "SEV-1"
	end
	if impact.purchasesBroken == true or crash >= 0.05 then
		return "SEV-2"
	end
	if impact.degradedFeature == true or crash >= 0.01 then
		return "SEV-3"
	end
	return "SEV-4"
end

function IncidentOps.shouldRollback(
	prevVersion: number,
	newVersion: number,
	baselineErrorRate: number,
	newErrorRate: number
): boolean
	return newVersion > prevVersion and newErrorRate >= baselineErrorRate * 3 and newErrorRate >= 0.02
end

function IncidentOps.validateRecoveryPlan(steps: { string }): (boolean, string)
	local pos: { [string]: number } = {}
	for i, step in steps do
		if step == "hard_restart_first" or step == "overwrite_active_session" then
			return false, "unsafe_" .. step
		end
		if pos[step] == nil then
			pos[step] = i
		end
	end
	local required = {
		"kill_switch",
		"rollback_or_fix",
		"scope_affected",
		"delayed_restart",
		"kick_affected",
		"merge_restore",
		"postmortem",
	}
	for _, req in required do
		if pos[req] == nil then
			return false, "missing_" .. req
		end
	end
	if pos.kill_switch > pos.delayed_restart then
		return false, "kill_switch_after_restart"
	end
	if pos.rollback_or_fix > pos.delayed_restart then
		return false, "rollback_after_restart"
	end
	if pos.delayed_restart > pos.merge_restore then
		return false, "restore_before_drain"
	end
	if pos.scope_affected > pos.merge_restore then
		return false, "restore_before_scope"
	end
	if pos.kick_affected > pos.merge_restore then
		return false, "restore_while_players_in_session"
	end
	return true, "safe"
end
```

Passes: `kill_switch_off`, `kill_switch_on`, `kill_switch_nil_default`, `kill_switch_strict_bool`, `sev1_corruption`, `sev1_exploit`, `sev2_purchases`, `sev2_crash_spike`, `sev3_degraded`, `sev4_minor`, `rollback_spike`, `rollback_same_version`, `rollback_small_noise`, `rollback_not_3x`, `plan_safe`, `plan_rejects_hard_restart`, `plan_rejects_early_restore`, `plan_rejects_late_kill`, `plan_requires_postmortem`, `plan_requires_scope_first`, `plan_rejects_restore_in_session`.
