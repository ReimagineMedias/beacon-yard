# Track B, swarm rescue: what was wrong and how to fix it

Starts from the `track/b-swarm-rescue` branch (cut from the `m17-live-season` game). Show this after you have tried. The check is `challenges/track-b-rescue.luau`; run it in Play from the server command bar:

```lua
game.ServerScriptService.RunGameTests:Invoke("track-b-rescue", "track-b-rescue")
```

It runs `RunLoadTest` with 50 bots, 40 crawlers and 20 seconds, then a soak of 300 joins and leaves. It passes on the healthy `m17-live-season` game and fails on the starter until the four problems below are fixed. The fixes restore what the healthy game does, so the other playtests (`net_meter`, `drone_authority`, `crawler_sense`, `leak_scope`) go green too.

Not measured in Studio by whoever wrote the starter: the exact milliseconds depend on your machine. The regressions are the cause, and the budgets decide the verdict. The `Frame` line is the server's own work per frame (`Stats.HeartbeatTime`), so it does not move with your frame cap; on a healthy build expect a few milliseconds. The `FrameInterval` line is the time between frames, printed as `info` with no budget: the check ignores it, and so should you. The starter fails on `CrawlerService` and on the scope leak.

## 1. The drones are parts the server pivots every frame (`DroneService`)

Each drone has a body part, and `stepDrones` pivots it on every Heartbeat. Every client in range receives a CFrame update for every drone, 60 times a second, whether or not the drone moved much.

Fix: a drone is a table with no part on the server. Send the drones each player can reach ten times a second, packed.

- Delete the body part (`DroneVisual.build` on the server, `placeBody`, the `body` and `colors` fields and the `Drone` tag).
- Put back `sendSnapshots`: every `1 / Config.DRONE_STREAM_HZ` seconds, `Relevance.recipients` per drone (zones from `ZoneLayout`, viewer id is the `UserId`), then one `DronePacket.pack` per player with only the drones that list them, sent with `FireClient` on the `DroneStream` UnreliableRemoteEvent. Report each send with `NetMeter.sent("DroneStream", buffer.len(packet), 1)`.
- Record `sentAt[seq % SENT_SLOTS]` and `sentSeq` for each send, so `sentTime` can answer.
- `DroneClient` already draws the body from the packets.

## 2. The crawlers are pivoted every frame and sense on the main thread (`CrawlerService`)

Two mistakes. The Heartbeat handler moves every crawler with `PivotTo` and reports it to `NetMeter` as a part update, so the per-player rate grows with the number of crawlers (40 crawlers at 60 Hz is far past 15 KB/s). And each crawler's step calls `snapshotTargets()` and senses on its own: with 40 crawlers and 50 targets the scheduler's tick does 40 snapshots and about 2000 distance checks in one frame, so the `CrawlerService` line and the whole `Frame` line go over budget.

Fix:

- Make the crawler a Humanoid the engine walks: unanchored root, `Humanoid:MoveTo` along the path's waypoints (`Jump` waypoints set `Humanoid.Jump`), `MoveTo` to its own position to stop, `SetNetworkOwner(nil)` in a `pcall`.
- Take one snapshot per scheduler tick (`snapshotTargets` in `schedule`), pass it to every step, and sense on the eight `SenseActors`: clone `SenseWorker` under each Actor, split the crawlers with `FrameBudget.splitBatches`, `SendMessage("Sense", batch, list, targets)` to each Actor that set `Ready`, read `targets[crawler.id]` on the next tick. A crawler with no answer yet is sensed once with `FrameBudget.sense`.
- Clear a removed crawler's `targets` entry for two ticks (`removedIds`), because a batch in flight can write it back.

## 3. A scope that is never forgotten (`PlayerScopes.release`)

`release` destroys the Trove but leaves the player's entry in `troves`. After every player has left the table still holds them, so `PlayerScopes.count()` only goes up, and a real server keeps every `Player` instance that ever joined.

Fix: set `troves[player] = nil` before `existing:Destroy()`.

## 4. The HUD builds its labels every frame (`Hud`)

A `RenderStepped` handler destroys the Coins and Phase labels and builds new ones, 60 times a second, so the GUI does allocation and layout work every frame for text that changes a few times a minute.

Fix: build the two labels once. Update their `Text` when `Store.watch` reports a new value, and refresh the clock on the 0.1 second loop the HUD used before (`task.wait(0.1)` while the screen is parented).

## Check yourself

1. `RunLoadTest:Invoke(50, 40, 20)`: no line is `OVER`. `FrameInterval` (about 16.7 ms at a 60 Hz cap) is info and never `OVER`.
2. `ServerScriptService.Server:GetAttribute("NetReport")` during the load: a few hundred bytes per second per system.
3. Run the check. You should see `TEST PASS` for `load_budgets`, `receive_rate` and `soak_leaks`, then `PASS CODE`.
4. Run the regular suite, `RunGameTests:Invoke()`.
