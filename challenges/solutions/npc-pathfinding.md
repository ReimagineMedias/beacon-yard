# NPC pathfinding challenge solution

Starts from `m06-drone-wrench`.

Show this after you have tried.

Edit `challenges/npc_pathfinding_work.luau`. Leave `challenges/npc-pathfinding.luau` alone. The check is pure Luau, so it needs no crawler and no Play session. From the command bar:

```lua
require(game.ReplicatedStorage.GameTests.challenges["npc-pathfinding"]).run(nil)
```

## The state table

Check the strongest condition first. A stun beats everything, a finished stun returns to Idle before anything else, and a failed path gives up.

```lua
function Work.nextState(state: CrawlerState, facts: CrawlerFacts): CrawlerState
	if facts.stunned then
		return "Stunned"
	end
	if state == "Stunned" then
		return "Idle"
	end
	local distance = facts.targetDistance
	if distance == nil then
		return "Idle"
	end
	if distance <= Work.ATTACK_RANGE then
		return "Attack"
	end
	if distance <= Work.SIGHT_RANGE and not facts.pathFailed then
		return "Chase"
	end
	return "Idle"
end
```

## The re-path throttle

A block ahead re-paths at once. Otherwise wait at least `MIN_REPATH_INTERVAL` since the last path, and then only if the target has moved `REPATH_DISTANCE` studs.

```lua
function Work.shouldRepath(now: number, lastPathAt: number, targetMoved: number, blockedAhead: boolean): boolean
	if blockedAhead then
		return true
	end
	if now - lastPathAt < Work.MIN_REPATH_INTERVAL then
		return false
	end
	return targetMoved >= Work.REPATH_DISTANCE
end
```

In m08's `CrawlerService`, both functions run inside one Heartbeat loop over every crawler, a few times a second, and each state change runs its side effects (compute a path on entering Chase, stop `MoveTo` on entering Stunned).

Look for `TEST PASS` on `idle_without_target`, `chase_in_sight`, `ignore_far`, `attack_in_range`, `stun_overrides`, `stun_recovers`, `give_up_on_failed_path`, `repath_blocked`, `repath_throttled`, `repath_target_moved` and `repath_idle`.
