# Multi-place, level 3: queue priority

Starts from `m11-two-places`.

Edit `challenges/match_priority_work.luau`. Leave `challenges/match-priority.luau` alone. The check is pure Luau, so it needs no queue and no second place:

```lua
require(game.ReplicatedStorage.GameTests.challenges["match-priority"]).run(nil)
```

## The function

`MemoryStoreQueue:AddAsync(value, expiration, priority)` hands out higher priorities first, and equal priorities in the order they were added. A rule that picks a number is a pure function, which is why it can be checked here without a queue:

```lua
function Work.priority(ownsPass: boolean, afterFailedTeleport: boolean): number
	if afterFailedTeleport then
		return 2
	end
	if ownsPass then
		return 1
	end
	return 0
end
```

Checking the strongest reason first gives "the higher of the two" for free. A player with both gets 2, the same as a plain retry, so a pass never stacks on top of a failure.

## Wiring it into the game

In `src/server/QueueService.luau`, `join` adds the entry. Pass the priority as the third argument:

```lua
line:AddAsync(entry, Config.QUEUE_ITEM_SECONDS, priority(player))
```

The pass is the `SpeedPass` attribute that `PassService` sets, so `player:GetAttribute("SpeedPass") == true` answers the first argument. The second needs one more flag: set it in the `TeleportInitFailed` handler, where the player is already known, and clear it when the player joins again.

One thing to think about before you ship it: a queue perk that is paid for changes who waits. That is a design decision, not just a code one. A retry bonus is fair to everyone, because it only repairs a failure. A pass bonus favours people who paid. Many games make queue priority cosmetic or tiny for exactly that reason.

Look for `TEST PASS` on `priority_plain`, `priority_pass`, `priority_retry` and `priority_not_summed`.
