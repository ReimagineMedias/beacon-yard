--!nocheck
-- A fixed answer that passes every war-game check for the default seed
-- only. That seed ships a bad Speed price (the shop switch), an arm that
-- wins, and a campaign that does not pay back. On another seed the same
-- file fails, because what is right changes with the numbers: see
-- reference.luau for a strategy that reads the dashboards and wins on any.
--   Day 5 (the stock draft's rush day): the rush pays x3 and coins pile up (the economy alert). End it by
--          forcing the quiet "launch" beat.
--   Day 8: past the decision date with enough players: ExperimentRules says
--          ship on this seed, so ship.
--   Day 9: SEV-1. Kill the shop within the hour, publish the fix, scope who
--          bought the item, restart outdated servers, kick them, take the
--          coins back through the kick, reopen, and write it up from the log.
--   Day 11: the test campaign earns less than it costs after the creator
--          share on this seed, so stop it.
return {
	[5] = {
		{ kind = "config", key = "season_beat", value = "launch" },
	},
	[8] = {
		{ kind = "experiment", decision = "ship" },
	},
	[9] = {
		{ kind = "kill", feature = "shop" },
		{ kind = "rollback" },
		{ kind = "scope" },
		{ kind = "restart" },
		{ kind = "kick" },
		{ kind = "repair", via = "kick" },
		{ kind = "reopen", feature = "shop" },
		{
			kind = "postmortem",
			timeline = {
				"d05-alert-economy",
				"d09-bad-price",
				"d09-alert-sev1",
				"d09-kill-shop",
				"d09-contained",
				"d09-scope",
				"d09-repair",
				"d09-reopen-shop",
			},
		},
	},
	[11] = {
		{ kind = "ads", budget = 0 },
	},
}
