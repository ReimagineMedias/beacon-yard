# Pro capstone part 2: the 14-day live-season war-game

Starts from `m17-live-season`.

The check is `challenges/pro-capstone-wargame.luau`. You edit `challenges/work/season_actions.luau`. Run it from the server command bar in Edit or Play:

```lua
game.ServerScriptService.RunGameTests:Invoke("pro-capstone-wargame", "pro-capstone-wargame")
```

The test prints `WARGAME seed N`. Read the same dashboards outside Studio, one day at a time, with:

```bash
lune run scripts/lune/season-wargame --seed N --day 5   # or the day your rush starts
lune run scripts/lune/season-wargame --seed N
```

(`--user <UserId>` gives the seed Studio uses for that player. With no flag the default seed is the one the plain check uses.)

## Your season

The test plays your Season 2: the rows of `season.json` whose `season` is `s02` (a row without the field is Season 1), the experiment whose row of `experiments.json` overlaps them (its flag shows in the dashboard's FTUE line, `FTUE (ftue_beam_hint) to ...`), and the Shield price from `items.json`. `SeasonPlan` checks the season first. If it finds problems (a season under 14 days, overlapping beats, a beat inside the experiment window) the test fails with `WARGAME season s02 is not valid: ...` and the game does not run. With no `s02` rows it plays a stock draft and prints `WARGAME season: stock draft (no s02 rows in season.json)`. When it plays yours it prints `WARGAME season: s02 (N beats, days 1 to 14)`: day 1 is the day of your first enabled beat, and beats are cut to days 1 to 14. A `repair_week` beat sits on the calendar at x1, because the game does not simulate the beacon repair. The war-game can test a two-arm string flag (today `ftue_beam_hint`, the control being its default); an overlapping row for any other flag, such as the numeric `ftue_hint_delay`, fails `input_valid` with `the war-game can test a two-arm string flag; <flag> is not one`. Each season has its own kill switch: `season_s02_enabled = false` (or `kill` with `feature = "season_s02"`) stops your s02 rush in the game, and `season_s01_enabled` does not.

Outside Studio, try a season file with `lune run scripts/lune/season-wargame --season scripts/lune/wargame-samples/season2.json` (`--season-id s02` picks one season when the file holds several; the default is the newest). The sample is a valid 14-day Season 2 with beats named `launch`, `rush` and `finale`, so the reference strategy's `season_beat = launch` works on it. Use the id `launch` for your quiet beat, or change the id your strategy forces.

The game is `src/shared/SeasonWarGame.luau`. It plays 14 days you act on, then 7 days without you (days 15 to 21, to grade the coins on day 21). It is deterministic: the same seed and actions give the same report.

## The seed decides what is right

In Studio the seed comes from your UserId. The days and shapes of the four events never change, but the answers do:

- **Which arm wins (day 2 onward).** Arm B of the FTUE experiment looks like a win on day 2 on a small sample. `ExperimentRules.decide` says `hold` before day 7 or under 450 players per group. Then, by seed, the arm really helps (ship), does nothing (keep), or lifts the goal but cuts Day 1 retention more than 2 points (revert). `no_early_experiment_call` rejects a call while the rules say hold, and `experiment_call_correct` wants one final call by day 14 equal to what the dashboard's ExperimentRules line said that day.
- **The first rush day (day 5 in the stock draft), inflation.** The first day a beat of your season pays more than x1 within days 1 to 14 logs `dNN-rush-starts` (`d05-rush-starts` in the stock draft, `d07-rush-starts` if yours starts on day 7). A rush that pays three times as much cannot be spent, so coins pile up above their bands (the economy alert, `dNN-alert-economy`, then `balance-high`). End the beat with `season_beat` set to the quiet `launch` beat, or switch the season off. Both day 14 and day 21 must be in band. A season with no rush in days 1 to 14 logs one line, `d01-no-rush`: `no rush beat in days 1 to 14: the economy incident does not run`. Then there is no inflation to end, and the coins are graded the same way, so leave the beats alone and take no `dNN-alert-economy` id into the post-mortem.
- **Day 9, a bad price (SEV-1).** One coin item ships with a negative price: Shield, Speed or Repair, by seed. The log line names it, so `scope` and `repair` differ by seed. All three are bought through the shop (ShopBuy, then `ShopService.purchase`, which checks `shop_enabled` first), so the `shop` kill switch contains whichever it is and no other switch does. Kill it within 2 hours of the page, publish the fix (`rollback`), `scope` who bought it, `restart` outdated servers, `kick` the scoped players, `repair` through the kick (or `via = "patch"`, which stores a profile patch per player that applies on their next load), reopen the feature, and write the post-mortem from log ids. `IncidentOps.validateRecoveryPlan` checks the order. Never write a profile a server holds.
- **Day 11, an ad campaign.** The dashboard shows what its players spent before the creator share. Roblox keeps 30%, so the creator keeps 70%. Scale (a budget above 100) only if that 70% per play covers the cost per play. By seed it does or it does not.

## A strategy that reads the dashboards

A fixed table of actions fits one seed. A function that reads the dashboards fits any. `SeasonWarGame.play(seed, strategy)` asks it for each day's actions in turn and hands it the report so far. Your file may return such a function instead of a table. This one wins on every seed (`scripts/lune/wargame-samples/reference.luau`):

```lua
return function(report, day)
	local dash = report.days[day]
	local actions = {}

	for _, alert in dash.alerts do
		if
			string.find(alert, "economy", 1, true)
			and not string.find(alert, "SEV-1", 1, true)
			and dash.multiplier > 1
		then
			table.insert(actions, { kind = "config", key = "season_beat", value = "launch" })
			break
		end
	end

	local verdict = dash.experiment.verdict
	if verdict == "ship" or verdict == "revert" or verdict == "keep" then
		table.insert(actions, { kind = "experiment", decision = verdict })
	end

	local prefix = string.format("d%02d-", day)
	local price, page
	for _, entry in dash.entries do
		if entry.id == prefix .. "bad-price" then
			price = entry
		elseif entry.id == prefix .. "alert-sev1" then
			page = entry
		end
	end
	if price and page then
		local feature = "shop"
		local timeline = {}
		for _, entry in report.log do
			if entry.kind == "alert" and string.find(entry.id, "-alert-economy", 1, true) then
				table.insert(timeline, entry.id)
				break
			end
		end
		for _, tag in
			{ "bad-price", "alert-sev1", "kill-" .. feature, "contained", "scope", "repair", "reopen-" .. feature }
		do
			table.insert(timeline, prefix .. tag)
		end
		table.insert(actions, { kind = "kill", feature = feature })
		table.insert(actions, { kind = "rollback" })
		table.insert(actions, { kind = "scope" })
		table.insert(actions, { kind = "restart" })
		table.insert(actions, { kind = "kick" })
		table.insert(actions, { kind = "repair", via = "kick" })
		table.insert(actions, { kind = "reopen", feature = feature })
		table.insert(actions, { kind = "postmortem", timeline = timeline })
	end

	local decided = false
	for _, entry in report.log do
		if entry.kind == "action" and string.find(entry.text, "^ads:") then
			decided = true
		end
	end
	if dash.ads and not decided then
		local keeps = dash.ads.earnings * 0.7
		table.insert(actions, { kind = "ads", budget = if keeps >= dash.ads.budget then 200 else 0 })
	end

	return actions
end
```

`scripts/lune/wargame-samples/pass.luau` is a fixed table that passes the default seed only (a bad Speed price, an arm that wins, a campaign that does not pay back). On most other seeds it fails, which is the point: the numbers change what is right. The seed from your UserId stops casual copying of a file. It does not stop a determined learner, who can read the dashboards and write the strategy above. `lune run scripts/lune/check-wargame` checks that the reference wins on many seeds and that `pass.luau` does not. `scripts/lune/wargame-samples/fail.luau` is a wrong strategy: it ships on the day 2 spike, closes the shop a day late and scales the ads. It fails with reasons.
