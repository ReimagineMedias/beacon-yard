# Track B: swarm rescue

This branch is Beacon Yard after a rushed feature week. It plays, but it no longer fits its budgets once a real crowd arrives. Your job is to find out why with the profiler and the game's own meters, fix it, and prove it with the check below.

You do not get a list of causes. You get symptoms and targets.

## Targets

| What | Target | Where it is measured |
|---|---|---|
| Server milliseconds per frame, p95, for every system | At or under `Config.FRAME_BUDGETS_MS` (Frame 16.7, CrawlerService 3, BotMovement 0.5, PlayerState 1, RemoteGuard+Swing 1, DroneStream 0.5) | The table `RunLoadTest` prints |
| Data each player receives per second, all systems together | Under 15 KB/s | `NetMeter.report()` (the `NetReport` attribute on the Server script) |
| Memory held after players join and leave | Growth under 2% across 300 joins and leaves | `PlayerScopes.count()` before and after |

## Symptoms

- In Play, `game.ServerScriptService.RunLoadTest:Invoke(50, 40, 20)` prints a table with lines marked `OVER`, and the whole-frame line is one of them. The server drops below 60 frames a second while it runs.
- With 40 crawlers out, the `NetReport` attribute shows the per-player rate far above the target. Studio's Network Stats (Shift+F3) agrees.
- After many players have joined and left, a server still holds data for players who are gone. The playtest `leak_scope` fails.
- On the client, the Developer Console's Script Profiler and the MicroProfiler show the HUD script near the top of every frame, and the number of GUI instances the HUD touches per second is far above what changes on screen.
- Several of the Studio playtests in `tests/` fail on this branch (`net_meter`, `drone_authority`, `crawler_sense`, `leak_scope`). Read each failure as a symptom, not as a recipe.

## How to measure

1. Build and sync: `rojo build default.project.json -o build/beacon-yard.rbxlx`, open the place, connect Rojo, press Play.
2. Open the Developer Console (Ctrl+F9), choose Server, start the Script Profiler, then run the load test from the server command bar. The labels in `docs/perf-budget.md` show up by name.
3. Read the table. Read `ServerScriptService.Server:GetAttribute("NetReport")` in the command bar while the load test runs.
4. For the client, record the MicroProfiler (Ctrl+F6) with the HUD on screen.

## The check

`challenges/track-b-rescue.luau` runs the load test with 50 bots, 40 crawlers and 20 seconds, then a soak of 300 joins and leaves. It passes when every system is inside its budget, the per-player receive is under 15 KB/s and the soak leaves nothing behind. It fails on this branch until you fix it. Run it in Play from the server command bar:

```lua
game.ServerScriptService.RunGameTests:Invoke("track-b-rescue", "track-b-rescue")
```

It takes about half a minute and needs the network (the load test builds its bots from a default R15 rig). The regular suite, `RunGameTests:Invoke()`, should be green again when you are done. `node scripts/check-challenges.mjs`, `stylua`, `selene` and the Lune specs must stay green too.

Keep the game playable: the wrench still hurts the drone and the crawlers, the drone still chases, and the HUD still shows the coins and the round.
