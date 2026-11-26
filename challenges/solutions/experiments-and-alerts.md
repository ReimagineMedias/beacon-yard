# Experiments and alerts level 3: guard the price, decide, alert

Starts from `m14-ship`.

The check is `challenges/experiments-and-alerts.luau`. It is not part of the default suite. It needs no experiment, no published place and no Creator Hub data: every number is written into the test. Edit `challenges/work/experiment_rules.luau`, not the test.

Run it in Studio from the server command bar while the game is playing:

```lua
game.ServerScriptService.RunGameTests:Invoke("experiments-and-alerts", "experiments-rules")
```

The test uses `Config.SPEED_PRICE` (25) as the default and the bounds from the lesson (10 to 60 coins). The readouts follow the Experiments page on Roblox's docs: a result is a percent change with a confidence interval, and it is significant when the interval does not overlap 0.

## Solution

`work/experiment_rules.luau`

```lua
function Rules.speedPrice(raw: unknown, default: number, min: number, max: number): number
	if typeof(raw) ~= "number" or raw ~= raw then
		return default
	end
	return math.clamp(math.round(raw), min, max)
end

function Rules.significant(result: Interval): boolean
	return result.lower > 0 or result.upper < 0
end

function Rules.decide(readout: Readout): (string, string?)
	if readout.srm then
		return "restart", nil
	end
	if readout.daysRun < readout.plannedDays then
		return "wait", nil
	end
	local goal = readout.goal
	if not Rules.significant(goal) or goal.upper < 0 then
		return "keep control", nil
	end

	local names = {}
	for name in readout.guardrails do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		local guard = readout.guardrails[name]
		if Rules.significant(guard) and guard.upper < 0 then
			return "trade-off", name
		end
	end
	return "ship variant", nil
end

function Rules.durationValid(granularity: string, duration: number): boolean
	if duration ~= math.floor(duration) or duration < 1 or duration > 10 then
		return false
	end
	if granularity == "minute" then
		return duration >= 5
	end
	return true
end

function Rules.alertFires(points: { number }, above: number, duration: number): boolean
	if duration < 1 or #points < duration then
		return false
	end
	for i = #points - duration + 1, #points do
		if points[i] <= above then
			return false
		end
	end
	return true
end
```

`speedPrice` treats the config as untrusted input even though your team wrote it: a typo can make it a string, and NaN is a number that is not equal to itself. Rounding keeps prices in whole coins, and the clamp means a slip such as 500 can never price Speed out of the shop.

`decide` checks whether the data can be trusted before it reads any metric. A sample ratio mismatch means players were not split as planned, so the result is spoiled. An experiment that has not run its planned days can swing in and out of significance, so the answer is to wait. A goal that is significantly up while a guardrail is significantly down is not a win or a loss: it is a trade-off a person decides, so the function names the guardrail and stops there. Sorting the names makes the answer the same on every run, because a Luau table has no order.

`durationValid` and `alertFires` follow the Alerts page: a duration is 1 to 10 checks in a row, at least 5 for minute granularity, and a value equal to the threshold has not crossed it.

Passes: `price_variant`, `price_rounds`, `price_nil`, `price_text`, `price_nan`, `price_clamped`, `sig_up`, `sig_down`, `sig_overlap`, `sig_touch`, `decide_srm_first`, `decide_wait`, `decide_flat`, `decide_down`, `decide_trade_off`, `decide_ship_noisy_guardrail`, `decide_ship`, `duration_minute_5`, `duration_minute_4`, `duration_hour_1`, `duration_day_10`, `duration_day_11`, `duration_zero`, `duration_fraction`, `alert_fires`, `alert_broken_run`, `alert_too_few`, `alert_strict`, `alert_empty`.
