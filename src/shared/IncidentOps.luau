--!strict

-- Severity, kill switch and recovery-plan rules the incident runbook uses.
-- The shop kill switch turns off only on an explicit false config value.
-- Severity maps an impact summary to SEV-1 through SEV-4.
-- The rollback rule fires on a new version with a clear error spike.
-- The recovery check keeps the Friday 5 PM drill steps in a safe order:
-- scope who was hit, and restore only once those players are out of
-- session (a drained server version is not enough, because a session lock
-- belongs to the player and the player rejoins a new server).
-- This is the finished version of the incidents challenge.

export type Impact = {
	dataCorruption: boolean?,
	joinBlocked: boolean?,
	economyExploit: boolean?,
	purchasesBroken: boolean?,
	degradedFeature: boolean?,
	crashRate: number?,
}

local IncidentOps = {}

local REQUIRED_STEPS = {
	"kill_switch",
	"rollback_or_fix",
	"scope_affected",
	"delayed_restart",
	"kick_affected",
	"merge_restore",
	"postmortem",
}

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
	for _, req in REQUIRED_STEPS do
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

return IncidentOps
