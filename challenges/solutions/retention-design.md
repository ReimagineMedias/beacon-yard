# Retention by design, level 3: quest rotation and forgiving streaks

Starts from `m14-ship`.

The check is `challenges/retention-design.luau`. It is not part of the default suite. You edit `challenges/work/retention_rules.luau`. It needs no live DataStore and no 24-hour wait: it tests the pure server rules behind UTC day and week rollovers, deterministic daily quest rotation, progress clamping, idempotent quest claims, and a daily streak with a one-day grace window on a seven-day cooldown.

```lua
game.ServerScriptService.RunGameTests:Invoke("retention-design", "retention-rules-lab")
```

- `utc_day_rollover`, `utc_week_rollover`: integer division of Unix seconds by `86400` and `604800` so every server agrees on the reset boundary in UTC.
- `dailies_deterministic_distinct`, `dailies_rotate_across_days`, `dailies_clamped_to_pool`: seeded deterministic selection from the daily pool gives every player three unique quests for a given UTC day, rotates across days, and clamps cleanly when asked for more than the pool holds.
- `progress_clamps_and_filters`, `claim_rejects_incomplete`, `claim_once_only`: only positive amounts for matching event names advance a slot, progress caps at `target`, and claiming sets `slot.claimed = true` so a second claim pays nothing.
- `streak_start`, `streak_same_day_noop`, `streak_next_day`, `streak_grace_day`, `streak_grace_cooldown`, `streak_grace_recharges`, `streak_multi_day_gap_resets`: playing tomorrow increments the streak, playing again the same UTC day is a no-op, missing one day consumes the grace window if at least `GRACE_COOLDOWN_DAYS` (7) have passed since the last grace, and missing two or more days resets the streak to 1.

The stock file returns zeros, empty lists and `"same_day"`. It fails 14 of the 15 checks.

## Sketch

`work/retention_rules.luau`

```lua
function Retention.utcDay(unixSeconds: number): number
	return math.floor(unixSeconds / Retention.SECONDS_PER_DAY)
end

function Retention.utcWeek(unixSeconds: number): number
	return math.floor(unixSeconds / Retention.SECONDS_PER_WEEK)
end

function Retention.pickDailies(pool: { QuestDef }, dayKey: number, count: number): { QuestDef }
	local available = table.clone(pool)
	local picked: { QuestDef } = {}
	local limit = math.min(math.max(count, 0), #available)
	local state = math.abs(dayKey * 48271 + 17) % 65537
	for _ = 1, limit do
		state = (state * 48271 + 17) % 65537
		local index = (state % #available) + 1
		table.insert(picked, available[index])
		table.remove(available, index)
	end
	return picked
end

function Retention.recordProgress(slots: { QuestSlot }, defsById: { [string]: QuestDef }, event: string, amount: number)
	if amount <= 0 then
		return
	end
	for _, slot in slots do
		local def = defsById[slot.id]
		if def ~= nil and def.event == event and not slot.claimed then
			slot.progress = math.min(slot.target, slot.progress + amount)
		end
	end
end

function Retention.claimQuest(slot: QuestSlot): (boolean, number)
	if slot.claimed or slot.progress < slot.target then
		return false, 0
	end
	slot.claimed = true
	return true, slot.reward
end

function Retention.advanceStreak(state: StreakState, today: number): (StreakState, string)
	local last = state.lastDay
	if last == nil then
		return { count = 1, lastDay = today, lastGraceDay = state.lastGraceDay }, "started"
	end
	local gap = today - last
	if gap <= 0 then
		return { count = state.count, lastDay = last, lastGraceDay = state.lastGraceDay }, "same_day"
	end
	if gap == 1 then
		return { count = state.count + 1, lastDay = today, lastGraceDay = state.lastGraceDay }, "incremented"
	end
	if gap == 2 then
		local graceReady = state.lastGraceDay == nil or (today - state.lastGraceDay) >= Retention.GRACE_COOLDOWN_DAYS
		if graceReady then
			return { count = state.count + 1, lastDay = today, lastGraceDay = today }, "grace_used"
		end
	end
	return { count = 1, lastDay = today, lastGraceDay = state.lastGraceDay }, "reset"
end
```

In `m16-design-pass`, `QuestService` stores the active day key, week key, quest slots and `StreakState` inside the player's ProfileStore record (`DataMigration.template()`), updates progress from `CoinService`, `CombatService`, `CrawlerService` and `RoundService`, and logs `quest_completed` and `quest_claimed` (custom field: the quest id) and one `streak_updated` event (value: the new count, custom field: the outcome such as `incremented` or `grace_used`) through `Analytics.log` alongside `Analytics.coinSource`. A day counts for the streak on the player's first `drill_survived` of the UTC day, not on join, and the StreakBonus coin source is a `TimedReward`.
