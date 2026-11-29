--!strict

-- Starts from m17-live-season.
-- Learner file. Your answers to the 14-day live-season war-game: what you do
-- on each day of Season 2. The game plays the s02 rows of your season.json
-- (and the Shield price and FTUE experiment from your data); with no s02 rows
-- it plays a stock draft. Run it outside Studio to read the dashboards:
--   lune run scripts/lune/season-wargame
-- To try a season file without touching season.json, add
--   --season scripts/lune/wargame-samples/season2.json
-- It prints one dashboard per day, then the grade. Fix what it names, run
-- again. Days 15 to 21 run without you, so act on days 1 to 14.
--
-- The seed decides what is right: which coin item ships the bad price on
-- day 9 (and so which kill switch and which players), whether the FTUE arm
-- wins, does nothing or hurts, and whether the day 11 campaign pays back.
-- In Studio the seed comes from your UserId. The test prints it; run
--   lune run scripts/lune/season-wargame --seed <that number>
-- (or --user <your UserId>) to read the same dashboards.
--
-- The table maps a day number to the list of actions you take on that day.
-- An empty day is fine. Actions on a day happen in the order you list them.
-- On a quiet day they land at the end of it. A SEV-1 pages you at once, so
-- on that day they land one hour after the page.
--
-- The actions (anything else is reported as an error, not a crash):
--   { kind = "config", key = "...", value = ... }
--       Change an Experience Config. It goes through LiveFlags.read, so a
--       value out of range is clamped. Keys that matter here: season_beat
--       (force one beat of the season on now, by id), scrap_rush and
--       scrap_rush_multiplier (a manual Scrap Rush), season_s01_enabled,
--       season_s02_enabled and the other kill switches.
--   { kind = "kill", feature = "shop" }
--       Switch a feature off (shop_enabled = false). Other features:
--       upgrades, quests, offers, coop, metrics, season_s01, season_s02.
--   { kind = "reopen", feature = "shop" }
--       Switch a feature back on, once the price is fixed.
--   { kind = "rollback" }
--       Publish the previous good version. Running servers keep the old one.
--   { kind = "scope" }
--       Find the players who bought the bad item, from the economy events.
--       It logs how many.
--   { kind = "restart" }
--       Restart only the outdated servers, delayed, so players can leave.
--   { kind = "kick" }
--       Get the scoped players out of session, with a message.
--   { kind = "repair", via = "kick" }
--       Take the minted coins back (the runbook's merge_restore). via "kick"
--       writes the profiles of players who are out of session, so kick
--       first. via "patch" stores a profile patch per player that applies
--       on their next load, so it never touches a live profile. Scope first
--       either way.
--   { kind = "ads", budget = 100 }
--       Daily Robux budget of the ad campaign (from day 11).
--   { kind = "experiment", decision = "ship" }
--       ship, revert or keep closes the FTUE experiment and must be what
--       ExperimentRules says that day. extend keeps reading.
--   { kind = "postmortem", timeline = { "d09-...", ... } }
--       Your post-mortem: ids from the log lines the dashboards print,
--       at least 4, in time order, with the SEV-1 page and its containment.
--
-- The plan the runbook checks (IncidentOps.validateRecoveryPlan): kill
-- switch and fix before the restart, then scope, kick, repair, and a
-- post-mortem built from the log ids the dashboards print.
--
-- Advanced: instead of a table you may return a function(report, day) that
-- reads the dashboards and returns that day's actions (SeasonWarGame.play),
-- so one file can win on any seed.

type Actions = { [number]: { { [string]: unknown } } }

local actions: Actions = {
	-- [5] = {
	-- 	{ kind = "config", key = "season_beat", value = "launch" },
	-- },
}

return actions
