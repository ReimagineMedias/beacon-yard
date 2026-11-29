# Server performance budget

A server frame at 60 steps a second is 16.7 ms for everything. Each system gets a slice, and the load test says whether it stays inside it. The `Frame` line is the server's own work in that frame, not the time between frames. The slices are `Config.FRAME_BUDGETS_MS`; change them there, and this table with them.

## Budgets and how to measure

| System | Budget (ms per frame) | What the sample is | Profiler label |
|---|---|---|---|
| Frame | 16.7 | The server's task scheduler time per frame (`Stats.HeartbeatTime`), read on every Heartbeat | none |
| FrameInterval | none (info) | The Heartbeat dt, the time between frames. Shows pacing only, never over | none |
| CrawlerService | 3 | The scheduler's main-thread time per 10 Hz tick: snapshot, step every crawler, send batches. The sensing on the Actors is not in it | `CrawlerService` (main), `CrawlerSense` (each Actor) |
| BotMovement | 0.5 | Steering 50 LoadBot walkers | none (harness only) |
| PlayerState | 1 | Diff and flush for every player | `PlayerState` |
| RemoteGuard+Swing | 1 | Token bucket, argument check and rewound swing test | none (harness only) |
| DroneStream | 0.5 | Relevance, packing and the sends | `DroneStream` inside `DroneService` |

Other labels in the MicroProfiler: `MetricsFeed` (Heartbeat counters) and `CoinService` (one coin touch).

## Measured numbers

Not measured yet. The numbers have to come from Studio, so this table stays empty until someone runs the steps below. Do not fill it from memory.

| System | p50 ms | p95 ms | Budget ms | Over? |
|---|---|---|---|---|
| Frame | | | 16.7 | |
| FrameInterval | | | info | never |
| CrawlerService | | | 3 | |
| BotMovement | | | 0.5 | |
| PlayerState | | | 1 | |
| RemoteGuard+Swing | | | 1 | |
| DroneStream | | | 0.5 | |

## How to read the report

`LoadHarness` prints one line per system, slowest p95 first, built by `FrameBudget.report`:

- p50 is the typical frame. p95 is the value 95 of 100 frames stay under; it is the number players feel as a hitch, so the verdict uses it.
- `OVER` means p95 is above the budget. A system with no budget line is always `OVER` (it prints `none`): every system needs a budget.
- A system whose p50 is fine and p95 is not has rare slow frames. Look for work that happens in bursts (a path computed for many crawlers on the same tick, a save).
- `Frame` is the server's own work per frame (`Stats.HeartbeatTime` times 1000). `FrameInterval` is the time between frames: at a 60 Hz cap it reads about 16.7 ms even on an idle server, so it prints as `info` with no budget and is never `OVER`. If `Stats.HeartbeatTime` cannot be read, `Frame` falls back to the interval and the line says `(interval, not server work)`; do not judge the code by that line.
- If `Frame` is over but no system is, the cost is outside these labels (physics, replication, the engine). Look at the Server tab of the MicroProfiler.

## Steps

1. Play in Studio (Start Server and one client, or just Play). In the server command bar run `game.ServerScriptService.RunLoadTest:Invoke(50, 40, 20)`. It spawns 50 R15 bots and 40 crawlers, sets the `LoadTest` workspace attribute, prints the table, and cleans up. It needs the network to build the bot body.
2. For the Script Profiler: open the Developer Console (Ctrl+F9), choose Server, start recording, run the load test, and stop after 10 seconds. The labels above appear by name.
3. For the MicroProfiler: Server tab, capture during a drill (up to 60 frames). `CrawlerSense` should appear on several worker threads at once.
4. Copy the p50 and p95 into the table above.

## Native code

`--!native` is not on `DronePacket`. The lesson says to keep it only where the profiler shows the time drops, and that needs a Studio recording before and after. Add the line, record again, and keep it if the `DroneStream` p95 falls.
