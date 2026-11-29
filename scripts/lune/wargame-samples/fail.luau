--!nocheck
-- A plausible wrong strategy, to see what a failed season looks like.
--   Day 2: the lucky spike looks like a win, so it ships the experiment.
--   Day 5 (the stock draft's rush day): it lets the rush run.
--   Day 10: it notices the Shield and closes the shop a day late, with no
--          fix, restart or restore.
--   Day 11: the ad campaign "earns", so it spends four times more.
--   Day 12: it writes a post-mortem from memory, with an id that is not in
--          the log.
return {
	[2] = {
		{ kind = "experiment", decision = "ship" },
	},
	[10] = {
		{ kind = "kill", feature = "shop" },
	},
	[11] = {
		{ kind = "ads", budget = 400 },
	},
	[12] = {
		{ kind = "postmortem", timeline = { "d09-bad-price", "d09-alert-sev1", "d10-kill-shop", "d12-we-learned" } },
	},
}
