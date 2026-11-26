# LiveOps calendar level 3: event schedule and clamp rules

Starts from `m14-ship`.

The check is `challenges/liveops-calendar.luau`. You edit `challenges/work/liveops_calendar.luau`. It reads `Config` and your learner module only, so it runs from the server command bar in Edit or Play:

```lua
game.ServerScriptService.RunGameTests:Invoke("liveops-calendar", "liveops-calendar-rules")
```

What the stock file gets wrong, and what the test expects:

- `isBeatActive` ignores `startsAt` and `endsAt`. Check `beat.enabled == true`, reject inverted windows (`startsAt ~= nil and endsAt ~= nil and endsAt <= startsAt`), and require `startsAt <= now < endsAt` when the bounds are present.
- `resolveMultiplier` returns `defaultMult` even when `enabled` is false and skips clamping. Return `1` whenever `enabled ~= true`. When `rawValue` is a finite number (`typeof(rawValue) == "number" and rawValue == rawValue and rawValue ~= math.huge and rawValue ~= -math.huge`), clamp it to `[1, maxMult]`; otherwise return `math.clamp(defaultMult, 1, maxMult)`.
- `hasOverlap` always returns `false`. Compare every pair of enabled beats that have finite `startsAt` and `endsAt`, and return `true` when `a.startsAt < b.endsAt and b.startsAt < a.endsAt`. Strict `<` ensures back-to-back beats (`a.endsAt == b.startsAt`) do not collide.
- `qaGateReady` always returns `true, "ready"`. Validate `stagedTested`, non-empty `killSwitchKey`, `rollbackPlan`, and non-empty `kpiTarget` in order.
- `kpiLiftPercent` divides by `baseline` even when `baseline <= 0`. Return `nil` for non-positive baselines.

## Sketch

`challenges/work/liveops_calendar.luau`

```lua
function LiveOpsCalendar.isBeatActive(beat: EventBeat, now: number): boolean
	if beat.enabled ~= true then
		return false
	end
	if beat.startsAt ~= nil and beat.endsAt ~= nil and beat.endsAt <= beat.startsAt then
		return false
	end
	if beat.startsAt ~= nil and now < beat.startsAt then
		return false
	end
	if beat.endsAt ~= nil and now >= beat.endsAt then
		return false
	end
	return true
end

function LiveOpsCalendar.resolveMultiplier(
	enabled: unknown,
	rawValue: unknown,
	defaultMult: number,
	maxMult: number
): number
	if enabled ~= true then
		return 1
	end
	if typeof(rawValue) == "number" and rawValue == rawValue and rawValue ~= math.huge and rawValue ~= -math.huge then
		return math.clamp(rawValue, 1, maxMult)
	end
	return math.clamp(defaultMult, 1, maxMult)
end

function LiveOpsCalendar.hasOverlap(beats: { EventBeat }): boolean
	for i = 1, #beats do
		local a = beats[i]
		if a.enabled == true and a.startsAt ~= nil and a.endsAt ~= nil and a.endsAt > a.startsAt then
			for j = i + 1, #beats do
				local b = beats[j]
				if b.enabled == true and b.startsAt ~= nil and b.endsAt ~= nil and b.endsAt > b.startsAt then
					if a.startsAt < b.endsAt and b.startsAt < a.endsAt then
						return true
					end
				end
			end
		end
	end
	return false
end

function LiveOpsCalendar.qaGateReady(gate: QaGate): (boolean, string)
	if gate.stagedTested ~= true then
		return false, "staging"
	end
	if typeof(gate.killSwitchKey) ~= "string" or #gate.killSwitchKey == 0 then
		return false, "kill_switch"
	end
	if gate.rollbackPlan ~= true then
		return false, "rollback"
	end
	if typeof(gate.kpiTarget) ~= "string" or #gate.kpiTarget == 0 then
		return false, "kpi"
	end
	return true, "ready"
end

function LiveOpsCalendar.kpiLiftPercent(baseline: number, eventValue: number): number?
	if baseline <= 0 then
		return nil
	end
	return ((eventValue - baseline) / baseline) * 100
end
```

Passes: `beat_before_start`, `beat_at_start`, `beat_inside`, `beat_at_end`, `beat_disabled`, `beat_inverted`, `mult_disabled`, `mult_clamped_high`, `mult_clamped_low`, `mult_nan_inf`, `mult_valid`, `overlap_back_to_back`, `overlap_detected`, `overlap_ignores_disabled`, `qa_ready`, `qa_missing_staging`, `qa_missing_kill_switch`, `qa_missing_rollback`, `qa_missing_kpi`, `kpi_lift_positive`, `kpi_lift_zero_base`.
