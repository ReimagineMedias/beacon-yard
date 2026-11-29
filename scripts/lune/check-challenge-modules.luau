--!nocheck
-- Runs course challenge tests against the game's own modules. Several pro
-- challenges ask learners to write a pure module that the game ships
-- finished (DronePacket, ExploitWatch, EconomySim...). This runs each
-- challenge's test with the game module in place of the learner file, so
-- if a lesson changes its contract, or the game changes its module, CI
-- says which one drifted.
--
-- Usage (from the repo root): lune run scripts/lune/check-challenge-modules

local process = require("@lune/process")

local DataModel = require("./lib/datamodel")

-- challenge test -> { learner file in challenges/work, game module path }
local PAIRS = {
	{ "data-driven-content", "content_rules", "src/shared/ContentRules.luau" },
	{ "network-budget", "drone_packet", "src/shared/DronePacket.luau" },
	{ "exploit-ops", "exploit_watch", "src/server/ExploitWatch.luau" },
	{ "economy-design", "economy_sim", "src/shared/EconomySim.luau" },
	{ "progression-design", "progression_curves", "src/shared/ProgressionCurves.luau" },
	{ "monetization-design", "offer_rules", "src/shared/OfferRules.luau" },
	{ "retention-design", "retention_rules", "src/shared/Quests.luau" },
	{ "ftue", "ftue_machine", "src/shared/FtueMachine.luau" },
	{ "game-feel", "feel_rules", "src/shared/FeelRules.luau" },
	{ "difficulty-and-balance", "balance_curve", "src/shared/WaveCurve.luau" },
	{ "designing-for-groups", "coop_rules", "src/shared/CoopRules.luau" },
	{ "prototype-and-blockout", "blockout_check", "src/shared/BlockoutCheck.luau" },
	{ "liveops-calendar", "liveops_calendar", "src/shared/LiveOpsCalendar.luau" },
	{ "incidents", "incident_ops", "src/shared/IncidentOps.luau" },
	{ "architecture-at-scale", "service_loader", "src/server/Loader.luau" },
	{ "state-and-replication", "player_state", "src/shared/StateDiff.luau" },
	{ "server-authority", "rewind_buffer", "src/shared/RewindBuffer.luau" },
	{ "big-worlds", "relevance", "src/shared/Relevance.luau" },
	{ "server-at-scale", "frame_budget", "src/shared/FrameBudget.luau" },
}

DataModel.mount(".", {})

local failures = 0
for _, pair in PAIRS do
	local test, learner, gamePath = pair[1], pair[2], pair[3]
	local work = DataModel.folder("challenges/.game-" .. test, "work", {
		[learner] = DataModel.module(gamePath, learner),
	})
	local folder = DataModel.folder("challenges/.game-root-" .. test, "challenges", { work = work })
	local challengeModule = DataModel.module("challenges/" .. test .. ".luau", test, folder)
	local ok, challenge = pcall(DataModel.require, challengeModule)
	if not ok then
		failures += 1
		print(string.format("FAIL %s: could not load (%s)", test, tostring(challenge)))
		continue
	end
	local passed, failed = 0, {}
	local ran, err = pcall(challenge.run, {
		expect = function(name, good, reason)
			if good then
				passed += 1
			else
				table.insert(failed, name .. ": " .. tostring(reason))
			end
		end,
	})
	if not ran then
		table.insert(failed, "error: " .. tostring(err))
	end
	failures += #failed
	print(
		string.format(
			"%s %s with %s: %d checks passed",
			if #failed == 0 then "ok  " else "FAIL",
			test,
			gamePath,
			passed
		)
	)
	for _, line in failed do
		print("     " .. line)
	end
end
if failures > 0 then
	process.exit(1)
end
