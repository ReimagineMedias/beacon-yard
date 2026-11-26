# Pro capstone level 3: season config and post-mortem checklist

Starts from `m17-live-season`. The deliverable is Season 2 on m17: season id `s02`, its beats in `season.json`, its track in `seasonTrack.json`, one progression lever and one FTUE arm. `lune run scripts/lune/check-data` checks the data (no enabled beat inside an experiment window, experiments of 14 to 60 days, a season of at least 14 days) and this test checks the config and the decision rule.

The check is `challenges/pro-capstone.luau`. You edit `challenges/work/pro_capstone.luau`. Run it from the server command bar in Edit or Play:

```lua
game.ServerScriptService.RunGameTests:Invoke("pro-capstone", "pro-capstone-season")
```

What the stock file gets wrong, and what the test expects:

- `validateSeasonConfig` always returns `true, {}`. Check `seasonId`, a finite `durationDays` from `1` to `60` (and at least `14` whenever `ftueExperiment` is set: a Roblox experiment runs 14 to 60 days), finite `eventMultiplier` in `[1, maxMultiplier]`, at least 5 strictly increasing positive `progressionTiers`, an optional `ftueExperiment` that, when set, has a non-empty `key`, `guardrailMetric`, and distinct `controlValue`/`variantValue`, plus a non-empty `killSwitchKey`.
- `experimentDecision` always returns `"ship"`. It takes the sample per arm, the minimum sample, and two confidence intervals `{ low, high }` in percentage points of change: the goal metric and the guardrail. Return `"hold"` before the decision date or while `samplePerArm < minSample`, then `"revert"` when `guardCi.high < -2` (the guardrail is surely worse than -2 points), then `"ship"` when `goalCi.low > 0` (the guardrail is not surely bad, or the revert would have fired), else `"keep"`. A non-significant result changes nothing: Roblox tells you not to act on it.
- `checkPostmortem` always returns `true, {}`. Check non-empty strings, non-negative finite metrics, at least 3 timeline entries, at least 2 action items with non-empty `task`, `owner`, and `dueDate`, `blameless == true`, and no blaming phrases (`"fault of"`, `"blamed"`, `"stupid mistake"`) in `summary`.

## Sketch

`challenges/work/pro_capstone.luau`

```lua
local function isFinite(n: unknown): boolean
	return typeof(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

function ProCapstone.validateSeasonConfig(cfg: SeasonConfig, maxMultiplier: number): (boolean, { string })
	local reasons: { string } = {}
	if typeof(cfg.seasonId) ~= "string" or #cfg.seasonId == 0 then
		table.insert(reasons, "seasonId")
	end
	local exp = cfg.ftueExperiment
	-- A Roblox experiment runs 14 to 60 days, so a season that holds one
	-- needs at least 14.
	local minDays = if exp ~= nil then 14 else 1
	if not isFinite(cfg.durationDays) or cfg.durationDays < minDays or cfg.durationDays > 60 then
		table.insert(reasons, "durationDays")
	end
	if not isFinite(cfg.eventMultiplier) or cfg.eventMultiplier < 1 or cfg.eventMultiplier > maxMultiplier then
		table.insert(reasons, "eventMultiplier")
	end
	if typeof(cfg.progressionTiers) ~= "table" or #cfg.progressionTiers < 5 then
		table.insert(reasons, "progressionTiers_count")
	else
		local prev = 0
		for _, xp in cfg.progressionTiers do
			if not isFinite(xp) or xp <= prev then
				table.insert(reasons, "progressionTiers_order")
				break
			end
			prev = xp
		end
	end
	if
		exp ~= nil
		and (
			typeof(exp.key) ~= "string"
			or #exp.key == 0
			or typeof(exp.guardrailMetric) ~= "string"
			or #exp.guardrailMetric == 0
			or exp.controlValue == exp.variantValue
		)
	then
		table.insert(reasons, "ftueExperiment")
	end
	if typeof(cfg.killSwitchKey) ~= "string" or #cfg.killSwitchKey == 0 then
		table.insert(reasons, "killSwitchKey")
	end
	return #reasons == 0, reasons
end

function ProCapstone.experimentDecision(
	samplePerArm: number,
	minSample: number,
	goalCi: Interval,
	guardCi: Interval,
	beforeDecisionDate: boolean?
): string
	if beforeDecisionDate == true or samplePerArm < minSample then
		return "hold"
	end
	if guardCi.high < -2 then
		return "revert"
	end
	if goalCi.low > 0 then
		return "ship"
	end
	return "keep"
end

function ProCapstone.checkPostmortem(report: PostmortemReport): (boolean, { string })
	local reasons: { string } = {}
	if typeof(report.title) ~= "string" or #report.title == 0 then
		table.insert(reasons, "title")
	end
	if typeof(report.period) ~= "string" or #report.period == 0 then
		table.insert(reasons, "period")
	end
	if typeof(report.summary) ~= "string" or #report.summary == 0 then
		table.insert(reasons, "summary")
	end
	for _, metric in { report.baselineD1, report.seasonD1, report.baselineArpdau, report.seasonArpdau } do
		if not isFinite(metric) or metric < 0 then
			table.insert(reasons, "metrics")
			break
		end
	end
	if typeof(report.timeline) ~= "table" or #report.timeline < 3 then
		table.insert(reasons, "timeline")
	end
	if typeof(report.actionItems) ~= "table" or #report.actionItems < 2 then
		table.insert(reasons, "actionItems")
	else
		for _, item in report.actionItems do
			if
				typeof(item.task) ~= "string"
				or #item.task == 0
				or typeof(item.owner) ~= "string"
				or #item.owner == 0
				or typeof(item.dueDate) ~= "string"
				or #item.dueDate == 0
			then
				table.insert(reasons, "actionItems_fields")
				break
			end
		end
	end
	if report.blameless ~= true then
		table.insert(reasons, "blameless")
	end
	if typeof(report.summary) == "string" then
		local lower = string.lower(report.summary)
		for _, phrase in { "fault of", "blamed", "stupid mistake" } do
			if string.find(lower, phrase, 1, true) ~= nil then
				table.insert(reasons, "blaming_language")
				break
			end
		end
	end
	return #reasons == 0, reasons
end
```

Passes: `season_valid`, `season_mult_over_max`, `season_duration_short`, `season_duration_13_with_experiment`, `season_duration_over_60`, `season_short_without_experiment`, `season_tiers_non_increasing`, `season_exp_same_arm`, `season_missing_kill`, `exp_hold_low_sample`, `exp_hold_before_decision_date`, `exp_revert_guardrail`, `exp_guardrail_not_surely_bad`, `exp_guardrail_edge`, `exp_ship_winner`, `exp_keep_not_significant`, `exp_keep_negative`, `postmortem_valid`, `postmortem_short_timeline`, `postmortem_missing_owner`, `postmortem_blaming_text`.
