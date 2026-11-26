# The first five minutes (FTUE), level 3: state machine and skip rules

Starts from `m14-ship`.

The check is `challenges/ftue.luau`. It is not part of the default suite. You edit `challenges/work/ftue_machine.luau`. It tests the pure rules that drive Beacon Yard's five-step FTUE: step lookup, returning-player skip, monotonic progress (including out-of-order completion), timed hints on the first drill, and funnel leak detection.

```lua
game.ServerScriptService.RunGameTests:Invoke("ftue", "ftue-state-machine")
```

- `step_indices`: maps `"Joined"`, `"FirstCoin"`, `"StartedDrill"`, `"SurvivedDrill"`, `"FirstPurchase"` to `1..5`, and unknown names to `0`.
- `returning_player_skip`: players at or past step 5 (`COMPLETE_STEP`) skip all FTUE cues.
- `advance_forward`, `advance_allows_skip_forward`, `advance_rejects_back_repeat_unknown`: steps move strictly forward, matching `Analytics.onboarding` in `src/server/Analytics.luau`, so a player who starts a drill before grabbing a coin still advances to step 3 and never regresses.
- `cues_by_step`, `timed_hint_on_drill`, `cues_off_for_veteran_or_unloaded`: steps 1, 2 and 4 show their visual cues immediately; step 3 waits until `elapsedSeconds >= hintDelay` before showing `"wrench_hint"`, so players who already swing never see nagging text.
- `biggest_leak_finds_worst_drop`, `biggest_leak_single_step`: calculates step-to-step relative drop-off (`1 - current / previous`) and names the biggest leak.

The stock file returns `0`, `false`, `"none"` and `nil`. It fails 7 of the 10 checks.

## Sketch

`work/ftue_machine.luau`

```lua
function Ftue.stepIndex(stepName: string): number
	return table.find(Ftue.STEPS, stepName) or 0
end

function Ftue.shouldSkip(savedStep: number): boolean
	return savedStep >= Ftue.COMPLETE_STEP
end

function Ftue.advance(savedStep: number, stepName: string): (number, boolean)
	local index = Ftue.stepIndex(stepName)
	if index <= 0 or index <= savedStep then
		return savedStep, false
	end
	return index, true
end

function Ftue.activeCue(savedStep: number, elapsedSeconds: number, hintDelay: number): CueKind
	if savedStep < 1 or Ftue.shouldSkip(savedStep) then
		return "none"
	end
	if savedStep == 1 then
		return "pad_beam"
	elseif savedStep == 2 then
		return "beacon_beam"
	elseif savedStep == 3 then
		return if elapsedSeconds >= hintDelay then "wrench_hint" else "none"
	elseif savedStep == 4 then
		return "shop_highlight"
	end
	return "none"
end

function Ftue.biggestLeak(funnel: { StepCount }): (string?, number)
	if #funnel < 2 then
		return nil, 0
	end
	local worstStep: string? = nil
	local worstDrop = -1
	for i = 2, #funnel do
		local prev = funnel[i - 1].players
		local curr = funnel[i].players
		if prev > 0 then
			local drop = 1 - (curr / prev)
			if drop > worstDrop then
				worstDrop = drop
				worstStep = funnel[i].step
			end
		end
	end
	if worstStep == nil then
		return nil, 0
	end
	return worstStep, worstDrop
end
```

In `m16-design-pass`, `Analytics.onboarding` mirrors `data.onboardingStep` to the player's `OnboardingStep` attribute on join and on every advance, and `FtueClient` calls `Ftue.activeCue` with the per-player `ftue_hint_delay` value read through `ConfigService:GetConfigForPlayerAsync`.
