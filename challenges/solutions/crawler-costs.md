# Pathfinding, level 2: material costs

Starts from `m08-crawler`.

The check is `challenges/crawler-costs.luau`. `CrawlerBrain` is pure, so run it from the server command bar:

```lua
require(game.ReplicatedStorage.GameTests.challenges["crawler-costs"]).run(nil)
```

Every material costs 1 to walk on by default. `PathfindingService:CreatePath` takes a `Costs` table whose keys are `Enum.Material` names as strings, and the path with the lowest total cost wins. In `CrawlerBrain.agentParams`:

```lua
return {
	AgentRadius = 2,
	AgentHeight = 3,
	AgentCanJump = true,
	AgentCanClimb = false,
	WaypointSpacing = 4,
	Costs = {
		Neon = 20,
		Metal = 0.5,
	},
}
```

Why 20 and not `math.huge`: `math.huge` makes a material non-traversable, and the pads are Neon. A player standing on a pad would then be unreachable, `ComputeAsync` would fail, and the brain would send the crawler back to Idle. A high finite cost means the crawler goes around a pad when the detour is shorter than 20 studs of pad, and crosses it when there is no other way. The Roblox pathfinding guide calls this a "last option" cost.

`Metal` at 0.5 pulls paths onto the walkway when the detour is cheap. Keep it above 0, because a cost of 0 or below makes the pathfinder chase the cheapest loop.

The path object is built once per crawler in `spawnCrawler`, so a change takes effect on the next spawn. Stop and start Play.
