# Game feel, level 3: hit confirm, hit stop and reduced motion

Starts from `m14-ship`.

The check is `challenges/game-feel.luau`. It is not part of the default suite. You edit `challenges/work/feel_rules.luau`. It checks the pure client feedback planner that turns server `CombatService` outcomes into hit confirm, 60 ms hit stop, camera shake gated on `Accessibility.reducedMotion()`, damage text and pitch-varied layered audio.

```lua
game.ServerScriptService.RunGameTests:Invoke("game-feel", "game-feel-confirm")
```

- `no_feedback_on_rejected`, `no_feedback_on_miss`: only a server-confirmed `"hit"` with positive damage triggers impact feedback. Rejected swings (inside `SWING_GAP = 0.4` or out of range) and misses fire nothing.
- `confirmed_drone_hit`, `confirmed_crawler_hit`: Drone hits use `0.45` shake amplitude and `0.06` s hit stop; Crawler hits use `0.3` shake; both emit `"-34"` damage text and `playLayeredClang = true`.
- `no_duplicate_hit_feedback`: the tracker records each `hitId` so a duplicate packet never double-triggers shake or sound.
- `reduced_motion_keeps_confirm_drops_shake`: when `reducedMotion` is true, `shakeAmplitude` and `hitStopSeconds` drop to `0`, while `playConfirm`, `damageText` and `playLayeredClang` stay active so players still receive unmistakable hit confirmation.
- `shake_envelope_decays_and_respects_reduced`: exponential damping `amplitude * math.exp(-Feel.SHAKE_DECAY * elapsedSeconds)` returns `0` under reduced motion or invalid inputs.
- `jitter_pitch_bounds`: maps a `[0, 1]` roll linearly across `basePitch * (1 - spread)` to `basePitch * (1 + spread)`, clamping out-of-range rolls.

The stock file triggers feedback on every outcome, ignores `reducedMotion` and never decays shake or varies pitch. It fails all 8 checks.

## Sketch

`work/feel_rules.luau`

```lua
local function emptyPlan(): FeedbackPlan
	return {
		playConfirm = false,
		hitStopSeconds = 0,
		shakeAmplitude = 0,
		damageText = nil,
		playLayeredClang = false,
	}
end

function Feel.planHitFeedback(
	tracker: ConfirmTracker,
	result: ServerHitResult,
	reducedMotion: boolean
): FeedbackPlan
	if result.outcome ~= "hit" or result.damage <= 0 then
		return emptyPlan()
	end
	if tracker.seen[result.hitId] then
		return emptyPlan()
	end
	tracker.seen[result.hitId] = true

	local hitStop = if reducedMotion then 0 else math.clamp(Feel.DEFAULT_HITSTOP_SECONDS, 0, Feel.MAX_HITSTOP_SECONDS)
	local baseShake = if result.target == "Drone" then 0.45 else 0.3
	local shake = if reducedMotion then 0 else baseShake

	return {
		playConfirm = true,
		hitStopSeconds = hitStop,
		shakeAmplitude = shake,
		damageText = "-" .. tostring(math.floor(result.damage)),
		playLayeredClang = true,
	}
end

function Feel.shakeEnvelope(amplitude: number, elapsedSeconds: number, reducedMotion: boolean): number
	if reducedMotion or amplitude <= 0 or elapsedSeconds < 0 then
		return 0
	end
	return amplitude * math.exp(-Feel.SHAKE_DECAY * elapsedSeconds)
end

function Feel.jitterPitch(basePitch: number, spread: number, unitRoll: number): number
	local u = math.clamp(unitRoll, 0, 1)
	local offset = (u * 2 - 1) * spread
	return basePitch * (1 + offset)
end
```

In `m16-design-pass`, `CombatService.trySwing` attaches an incrementing hit id, hit position, damage value and target tag to the confirmed `Feedback` call, and `CombatClient` runs the plan through `CameraClient` (shake), `SoundClient` (layered clang) and a pooled client damage-number popup while pausing only the local swing `AnimationTrack` with `AdjustSpeed(0)` for 60 ms.
