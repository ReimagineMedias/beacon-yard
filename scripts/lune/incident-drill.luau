--!nocheck
-- The incident drill (m17), the incidents lesson's practice run. It walks
-- the runbook in design/incident-runbook.md for one scenario: a bad shop
-- price ships. It classifies the impact with IncidentOps, prints each step
-- with the exact command for this game, and checks the order of the plan
-- you pass with IncidentOps.validateRecoveryPlan (kill switch and fix
-- before the restart, the affected players scoped and out of session before
-- any restore, a post-mortem at the end). It sends nothing: every Open Cloud command it prints carries
-- --dry-run. Drop --dry-run yourself, on a staging experience first.
--
-- Usage (from the repo root):
--   lune run scripts/lune/incident-drill
--   lune run scripts/lune/incident-drill -- --plan kill_switch,rollback_or_fix,scope_affected,delayed_restart,kick_affected,merge_restore,postmortem

local process = require("@lune/process")

local DataModel = require("./lib/datamodel")

DataModel.mount(".", {})
local IncidentOps = DataModel.shared("IncidentOps")
local LiveFlags = DataModel.shared("LiveFlags")

local args = process.args
local planArg = nil
for index, arg in args do
	if arg == "--plan" then
		planArg = args[index + 1]
	end
end

-- The drill: Shield ships at 4 coins instead of 40. Players buy shields
-- for nearly nothing; no data is corrupt, purchases still work.
local impact = { economyExploit = true }
local severity = IncidentOps.classifySeverity(impact)
print("Scenario: the Shield shipped at 4 coins instead of 40.")
print("Severity: " .. severity .. " (an economy exploit is SEV-1: it compounds every minute)")
print("")

local STEPS = {
	kill_switch = {
		"Stop the bleeding: close the shop for every server within one config read.",
		'node scripts/set-config.mjs shop_enabled=false --message "SEV-1 drill: shop closed" --dry-run',
	},
	rollback_or_fix = {
		"Fix the price in src/shared/data/items.json (or roll back to the last good place version), then deploy.",
		"lune run scripts/lune/check-data && node scripts/publish-place.mjs both build/beacon-yard.rbxlx --dry-run",
	},
	delayed_restart = {
		"Move players onto the fixed version: restart only outdated servers, with a delay so they can leave on their own.",
		"(Creator Dashboard > Configurations > Server management > Restart Servers: only outdated versions, delayed)",
	},
	scope_affected = {
		"Find who was hit: the players who bought a Shield while it cost 4 coins (the Shield coin-sink events in the Creator Hub economy view, or the server purchase log).",
		"(Creator Dashboard > Analytics > Economy events, filter the Shield SKU; write the user ids down)",
	},
	kick_affected = {
		"Get every affected player out of session: kick them with a message, or wait until they leave. A drained server version is not enough: the session lock belongs to the player, who rejoins a new server.",
		'(kick message: "We are fixing your coins. Please rejoin in a few minutes.")',
	},
	merge_restore = {
		"Take back the coins the cheap shields cost too little, per affected player, while they are out of session. For a player who has not left, write a profile patch instead; it applies on their next load.",
		'node scripts/write-profile-patch.mjs <universeId> <userId> shield-4coin-<userId> -36 "Shield sold at 4 coins" --dry-run',
	},
	postmortem = {
		"Re-open the shop, then write the blameless post-mortem: timeline, impact, cause, what caught it, action items with owners.",
		'node scripts/set-config.mjs shop_enabled=true --message "SEV-1 drill: shop open" --dry-run',
	},
}

local plan = {
	"kill_switch",
	"rollback_or_fix",
	"scope_affected",
	"delayed_restart",
	"kick_affected",
	"merge_restore",
	"postmortem",
}
if planArg then
	plan = string.split(planArg, ",")
end
for index, step in plan do
	local entry = STEPS[step]
	if entry then
		print(string.format("%d. %s: %s", index, step, entry[1]))
		print("   " .. entry[2])
	else
		print(string.format("%d. %s (not a step this runbook knows)", index, step))
	end
end
print("")
local ok, reason = IncidentOps.validateRecoveryPlan(plan)
print("Kill switches you can use: " .. table.concat(LiveFlags.killSwitches(), ", "))
print("Plan check: " .. (if ok then "safe" else "UNSAFE, " .. reason))
if not ok then
	process.exit(1)
end
