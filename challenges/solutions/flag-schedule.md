# Event flags, level 3: a schedule

Starts from `m14-ship`.

Edit `challenges/flag_schedule_work.luau`. Leave `challenges/flag-schedule.luau` alone. The check is pure Luau, so it needs no server and no Experience Config:

```lua
require(game.ReplicatedStorage.GameTests.challenges["flag-schedule"]).run(nil)
```

## The function

Check the switch first, then each end if it exists. The start is inclusive and the end is exclusive, the usual half-open range, so two back-to-back events never overlap at the second they meet:

```lua
function Work.activeNow(event: Event, now: number): boolean
	if not event.enabled then
		return false
	end
	local startsAt = event.startsAt
	if startsAt ~= nil and now < startsAt then
		return false
	end
	local endsAt = event.endsAt
	if endsAt ~= nil and now >= endsAt then
		return false
	end
	return true
end
```

A missing date leaves that side open, which is why the two `~= nil` checks sit inside their own `if`s and do not return true on their own.

## Wiring it into the game

The flag in `FlagService` is a pair of config keys. A schedule is two more: `scrap_rush_starts` and `scrap_rush_ends`, numbers in `os.time()` seconds, or one JSON key holding all of it. Read them from the same snapshot, pass `os.time()` as `now`, and make `coinMultiplier` return 1 when `activeNow` is false.

Server clocks are in sync with Roblox's, so `os.time()` is safe to compare across servers. Do not use a player's clock for this. The server decides every coin payout.

The Experience Configs guide describes the same idea with no code: a config can be staged and published at a chosen time, and a "Publish over 15 min" option rolls a change out gradually. Doing it in code buys you the end time, which the Creator Hub publish does not give you.

Look for `TEST PASS` on `schedule_switch_off`, `schedule_no_dates`, `schedule_before_start`, `schedule_start_inclusive`, `schedule_end_exclusive`, `schedule_only_end` and `schedule_only_start`.
