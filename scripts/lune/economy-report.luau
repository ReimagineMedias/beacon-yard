--!nocheck
-- Prints the 30-day economy simulation for every player type in
-- data/economy.json, from the prices and rewards in the data folder,
-- and exits 1 when one leaves its bands. Change a number in the JSON and
-- run it again before you ship the change.
--
-- Usage (from the repo root): lune run scripts/lune/economy-report [days] [eventMultiplier]

local process = require("@lune/process")

local DataModel = require("./lib/datamodel")

DataModel.mount(".", {})
local EconomyModel = DataModel.shared("EconomyModel")

local days = tonumber(process.args[1]) or EconomyModel.DAYS
local multiplier = tonumber(process.args[2]) or 1
print(string.format("economy-report: %d days, event multiplier %g", days, multiplier))
print("one pass of the upgrade tracks: " .. table.concat(EconomyModel.trackCosts(), ", "))
local failed = false
for _, verdict in EconomyModel.verdicts(days, multiplier) do
	local r = verdict.result
	print(
		string.format(
			"%-8s earned %6d  spent %6d  balance %6d  upgrades %2d  sink %.2f  upkeep %.2f  %s",
			verdict.archetype,
			r.totalEarned,
			r.totalSpent,
			r.balance,
			r.upgradesBought,
			r.sinkRatio,
			if r.totalEarned > 0 then r.upkeepSpent / r.totalEarned else 0,
			verdict.reason
		)
	)
	failed = failed or not verdict.ok
end
if failed then
	process.exit(1)
end
