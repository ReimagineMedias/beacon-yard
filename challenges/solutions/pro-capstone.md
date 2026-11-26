# Pro capstone level 3: season config and post-mortem checklist

Starts from `m14-ship`.

The check is `challenges/pro-capstone.luau`. You edit `challenges/work/pro_capstone.luau`. Run it from the server command bar in Edit or Play:

```lua
game.ServerScriptService.RunGameTests:Invoke("pro-capstone", "pro-capstone-season")
```

What the stock file gets wrong, and what the test expects:

- `validateSeasonConfig` always returns `true, {}`. Check `seasonId`, `durationDays` in `10..21`, finite `eventMultiplier` in `[1, maxMultiplier]`, at least 5 strictly increasing positive `progressionTiers`, an `ftueExperiment` with a non-empty `key`, `guardrailMetric`, and distinct `controlValue`/`variantValue`, plus a non-empty `killSwitchKey`.
- `experimentDecision` always returns `"ship"`. Check `samplePerArm < minSample` first (`"hold"`), then `guardrailDelta < -0.02` (`"revert"`), then `variantRate - controlRate >= 0.03` (`"ship"`), else `"keep"`.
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
	if not isFinite(cfg.durationDays) or cfg.durationDays < 10 or cfg.durationDays > 21 then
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
	local exp = cfg.ftueExperiment
	if
		typeof(exp) ~= "table"
		or typeof(exp.key) ~= "string"
		or #exp.key == 0
		or typeof(exp.guardrailMetric) ~= "string"
		or #exp.guardrailMetric == 0
		or exp.controlValue == exp.variantValue
	then
		table.insert(reasons, "ftueExperiment")
	end
	if typeof(cfg.killSwitchKey) ~= "string" or #cfg.killSwitchKey == 0 then
		table.insert(reasons, "killSwitchKey")
	end
	return #reasons == 0, reasons
end

function ProCapstone.experimentDecision(
	controlRate: number,
	variantRate: number,
	samplePerArm: number,
	minSample: number,
	guardrailDelta: number
): string
	if samplePerArm < minSample then
		return "hold"
	end
	if guardrailDelta < -0.02 then
		return "revert"
	end
	if variantRate - controlRate >= 0.03 then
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

Passes: `season_valid`, `season_mult_over_max`, `season_duration_short`, `season_tiers_non_increasing`, `season_exp_same_arm`, `season_missing_kill`, `exp_hold_low_sample`, `exp_revert_guardrail`, `exp_ship_winner`, `exp_keep_flat`, `postmortem_valid`, `postmortem_short_timeline`, `postmortem_missing_owner`, `postmortem_blaming_text`.
