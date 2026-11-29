--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local IncidentOps = require(ReplicatedStorage.Shared.IncidentOps)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("IncidentOps.isShopEnabled", function()
	it("turns off on boolean false", function()
		expect(IncidentOps.isShopEnabled(false)).toBe(false)
	end)

	it("stays on for true", function()
		expect(IncidentOps.isShopEnabled(true)).toBe(true)
	end)

	it("defaults to open when the config is nil", function()
		expect(IncidentOps.isShopEnabled(nil)).toBe(true)
	end)

	it("only treats boolean false as off", function()
		expect(IncidentOps.isShopEnabled("false")).toBe(true)
		expect(IncidentOps.isShopEnabled(0)).toBe(true)
	end)
end)

describe("IncidentOps.classifySeverity", function()
	it("calls data corruption SEV-1", function()
		expect(IncidentOps.classifySeverity({ dataCorruption = true })).toBe("SEV-1")
	end)

	it("calls an economy exploit SEV-1", function()
		expect(IncidentOps.classifySeverity({ economyExploit = true })).toBe("SEV-1")
	end)

	it("calls blocked joins SEV-1", function()
		expect(IncidentOps.classifySeverity({ joinBlocked = true })).toBe("SEV-1")
	end)

	it("calls broken purchases SEV-2", function()
		expect(IncidentOps.classifySeverity({ purchasesBroken = true })).toBe("SEV-2")
	end)

	it("calls a 6% crash rate SEV-2", function()
		expect(IncidentOps.classifySeverity({ crashRate = 0.06 })).toBe("SEV-2")
	end)

	it("calls a degraded feature SEV-3", function()
		expect(IncidentOps.classifySeverity({ degradedFeature = true, crashRate = 0.005 })).toBe("SEV-3")
	end)

	it("calls minimal impact SEV-4", function()
		expect(IncidentOps.classifySeverity({ crashRate = 0.002 })).toBe("SEV-4")
	end)
end)

describe("IncidentOps.shouldRollback", function()
	it("rolls back on a new version with a 6x error spike", function()
		expect(IncidentOps.shouldRollback(41, 42, 0.005, 0.03)).toBe(true)
	end)

	it("does not roll back when the version did not advance", function()
		expect(IncidentOps.shouldRollback(42, 42, 0.005, 0.05)).toBe(false)
	end)

	it("does not roll back below the 2% floor", function()
		expect(IncidentOps.shouldRollback(41, 42, 0.001, 0.005)).toBe(false)
	end)

	it("does not roll back below 3x baseline", function()
		expect(IncidentOps.shouldRollback(41, 42, 0.015, 0.03)).toBe(false)
	end)
end)

describe("IncidentOps.validateRecoveryPlan", function()
	it("accepts the ordered safe plan", function()
		local ok, why = IncidentOps.validateRecoveryPlan({
			"kill_switch",
			"rollback_or_fix",
			"scope_affected",
			"delayed_restart",
			"kick_affected",
			"merge_restore",
			"postmortem",
		})
		expect(ok).toBe(true)
		expect(why).toBe("safe")
	end)

	it("rejects a hard restart first", function()
		local ok = IncidentOps.validateRecoveryPlan({
			"hard_restart_first",
			"kill_switch",
			"rollback_or_fix",
			"scope_affected",
			"delayed_restart",
			"kick_affected",
			"merge_restore",
			"postmortem",
		})
		expect(ok).toBe(false)
	end)

	it("rejects overwriting an active session", function()
		local ok = IncidentOps.validateRecoveryPlan({
			"kill_switch",
			"rollback_or_fix",
			"overwrite_active_session",
			"scope_affected",
			"delayed_restart",
			"kick_affected",
			"merge_restore",
			"postmortem",
		})
		expect(ok).toBe(false)
	end)

	it("rejects restoring before the delayed restart", function()
		local ok, why = IncidentOps.validateRecoveryPlan({
			"kill_switch",
			"rollback_or_fix",
			"scope_affected",
			"kick_affected",
			"merge_restore",
			"delayed_restart",
			"postmortem",
		})
		expect(ok).toBe(false)
		expect(why).toBe("restore_before_drain")
	end)

	it("rejects a kill switch after the restart", function()
		local ok = IncidentOps.validateRecoveryPlan({
			"rollback_or_fix",
			"scope_affected",
			"delayed_restart",
			"kill_switch",
			"kick_affected",
			"merge_restore",
			"postmortem",
		})
		expect(ok).toBe(false)
	end)

	it("rejects a rollback after the restart", function()
		local ok = IncidentOps.validateRecoveryPlan({
			"kill_switch",
			"scope_affected",
			"delayed_restart",
			"rollback_or_fix",
			"kick_affected",
			"merge_restore",
			"postmortem",
		})
		expect(ok).toBe(false)
	end)

	it("requires a postmortem", function()
		local ok = IncidentOps.validateRecoveryPlan({
			"kill_switch",
			"rollback_or_fix",
			"scope_affected",
			"delayed_restart",
			"kick_affected",
			"merge_restore",
		})
		expect(ok).toBe(false)
	end)

	it("requires scoping the affected players, before the restore", function()
		local ok, why = IncidentOps.validateRecoveryPlan({
			"kill_switch",
			"rollback_or_fix",
			"delayed_restart",
			"kick_affected",
			"merge_restore",
			"postmortem",
		})
		expect(ok).toBe(false)
		expect(why).toBe("missing_scope_affected")
		local lateOk, lateWhy = IncidentOps.validateRecoveryPlan({
			"kill_switch",
			"rollback_or_fix",
			"delayed_restart",
			"kick_affected",
			"merge_restore",
			"scope_affected",
			"postmortem",
		})
		expect(lateOk).toBe(false)
		expect(lateWhy).toBe("restore_before_scope")
	end)

	it("requires the players to be out of session before the restore, not just drained servers", function()
		local ok, why = IncidentOps.validateRecoveryPlan({
			"kill_switch",
			"rollback_or_fix",
			"scope_affected",
			"delayed_restart",
			"merge_restore",
			"postmortem",
		})
		expect(ok).toBe(false)
		expect(why).toBe("missing_kick_affected")
		local lateOk, lateWhy = IncidentOps.validateRecoveryPlan({
			"kill_switch",
			"rollback_or_fix",
			"scope_affected",
			"delayed_restart",
			"merge_restore",
			"kick_affected",
			"postmortem",
		})
		expect(lateOk).toBe(false)
		expect(lateWhy).toBe("restore_while_players_in_session")
	end)
end)
