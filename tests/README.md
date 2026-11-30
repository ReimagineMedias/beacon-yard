# Playtests

These tests run inside a real Play session in Roblox Studio. Nothing is mocked: they move your character, call the same server functions the remotes call, and read what the game actually publishes. Rojo maps this folder to `ReplicatedStorage.GameTests`. `init.luau` returns a function and does nothing until you call it.

Each check prints one line:

- `TEST PASS <name>`
- `TEST FAIL <name>: <reason>`
- `TEST SKIP <name>: <reason>` when the check needs something this place does not have, such as a published place or an id in `Ids.luau`.

The server suite ends with `TEST SUITE DONE`, the client suite with `TEST CLIENT DONE`.

## Run the server suite

1. Press Play (or `start_stop_play` with `is_start: true` from Studio MCP).
2. Wait until `Workspace.Yard` exists and your character has spawned.
3. Switch the command bar to the server and run:

```lua
game.ServerScriptService.RunGameTests:Invoke()
```

4. Read the Output window (or `get_console_output`).
5. Stop Play.

Why a bindable: the command bar has its own `require` cache. A test that required `DataService` from the command bar would get a second copy of every service, with empty profiles. The server script requires this suite and creates `ServerScriptService.RunGameTests`, so invoking the bindable runs the suite inside the server script's cache.

To run one course challenge rather than the suite, pass its test name to the bindable. See [Challenges](../challenges/README.md#get-a-pass-code-in-studio) for the course ID and client command.

## Run the client half

In the same Play session, after the server suite, switch the command bar to the client and run:

```lua
require(game.ReplicatedStorage.GameTests.client)()
```

It checks the HUD, the UI scale of every screen, the actions bound on keyboard, gamepad and touch (`swing_action`, `zoom_action`, `settings_action`, `quests_action`), and `large_text`: it asks the server to turn Larger text on, checks that the HUD's coin label grew, then turns it off again.

## Settings

`settings_attributes` checks that every player starts with boolean `ReducedMotion` and `LargeText` attributes, that `SettingsService.set` flips one, and that a wrong name or a non-boolean value is refused. It puts the option back as it found it.

## Test-only attributes

The suite sets these on `workspace` for the length of one run. The game never sets them, and `Config.luau` keeps the real numbers.

| Attribute | Effect |
|---|---|
| `TestRoundSeconds` | Length of the Active phase. The real value is `Config.ROUND_SECONDS` (40). |
| `TestCooldownSeconds` | Length of the Cooldown phase. The real value is `Config.COOLDOWN_SECONDS` (8). |
| `TestCoinRespawnSeconds` | Delay before the next coin spawns. The real value is `Config.COIN_RESPAWN_SECONDS` (4). |
| `TestNoCrawler` | While true, starting a round does not spawn the scrap crawler. |

## Output must stay clean

`no_output_errors` watches Output from the start of the test round until the phase is Idle again. Any error fails it. A warning is ignored only when its text contains one of these needles. Anything else fails the test, including Analytics warnings, which a published place with Studio API access should not produce. The one `[Flags]` warning (`Experience configs are unavailable`, when `GetConfigAsync` fails, such as in an unpublished place) is not in the list, so it fails the test if it lands in the watched window. Every other `[Flags]` line is a `print`.

| Needle | Why it is allowed |
|---|---|
| `[Ids]` | A feature whose id in `Ids.luau` is 0 switched itself off. That is the expected state of a fresh clone. |
| `Config value not found for key` | The engine itself warns when the game reads an Experience Config key the experience has not defined. The game cannot silence it. `FlagService` reads each key once per snapshot and prints one `[Flags]` info line naming the unset keys, so there is at most one such warning per key. The failure message of `no_output_errors` says these are ignored. |
| `DataStore unavailable` | `DataService` warns once when ProfileStore has no DataStore access, which happens in an unpublished place or when Studio API access is off. ProfileStore then keeps profiles in an in-memory mock and does not write. |
| `DataStore session` | `StartSessionAsync` returned nil (it gave up waiting for another server's lock). This server keeps the player's coins in memory and does not write the key. |
| `Asset type does not match` | When a character spawns, Studio requests one of its own sounds with the wrong asset type. The game does not ask for it. |

## Crawler checks (from `m08`)

- `crawler_brain`: every rule of the state table and the re-path throttle, with no crawler.
- `crawler_path`: builds a wall in the empty north-west corner, spawns a crawler on one side and pins its target on the other. The straight line is blocked, so the crawler must enter Chase and walk around the end of the wall. Fails if it has not come within 5 studs in 25 seconds.
- `crawler_wrench`: two swings at a crawler (34 damage each, 68 health) destroy it and pay `CRAWLER_BOUNTY` coins. This proves the wrench reaches a part through its `Crawler` tag.

The round runs with `workspace.TestNoCrawler` set, so a crawler cannot bite the player and spoil the exact health numbers in the drone checks. A test crawler pins its target with a `TestTarget` Vector3 attribute on its root part. The game never sets either.

## Shop checks (from `m09`)

- `shop_labels`: every sentence on a shop button, from the pure `ShopLabels` functions.
- `shop_react` (client): the React packages are in `ReplicatedStorage.Packages`, and the panel holds every button under the name the old shop used.

## Two-place checks (from `m11`)

- `place_role`, `match_rules`: every answer of `PlaceRole.resolve` and `MatchRules` (queue entries, message validation, when a group is ready, the board text) as plain function calls.
- `lobby_build`: `LobbyBuilder.build` returns a complete lobby. The check builds it and removes it again.
- `queue_off`: with the two place ids at 0 the queue refuses instead of touching a MemoryStore. SKIP when both ids are set, because joining would use the real queue.
- `leaderboard_best`: records 42 and then 7 against a throwaway OrderedDataStore and expects 42 to stay. SKIP when DataStores are unavailable. It never writes to the real leaderboard.

A Lobby server runs a short suite instead (`lobby_built`, `lobby_profile`). A Match server skips the suite, because it starts its own round; run the suite in Solo.

## Money checks (from `m12`)


- `speed_pass`: at `SPEED_PASS_ID` 0 nobody owns the pass. With an id, the `SpeedPass` attribute must match `UserOwnsGamePassAsync` (SKIP if that call fails). `shop_speed` expects the pass bonus on top of the coin upgrade when the pass is owned.
- `badge_rules`: each badge returns `off` at 0. With an id, the first call is `queued` (or `already`, if the round already earned it) and the second is `already`. With a real id this can award you the badge.
- `onboarding_once`: a funnel step logs once, and an earlier step after a later one logs nothing. It puts the saved step back.
- `shop_speed_pass` (client): the Speed Pass button names `SPEED_PASS_ID` until it is set.

## Art checks (from `m13`)

- `walkway_variant`: the walkway is Metal, with `beacon_yard_plate` when that variant exists and no variant otherwise.
- `drone_rig` (during the round): the drone body `DroneVisual` builds (the server drone has no part) has four rotor parts on Motor6D joints, none anchored.
- `rotor_spin` (client): builds a one-rotor rig tagged `Drone` on the client, waits, and checks that `RotorClient` turned its `Motor6D.Transform`.

## Saving checks (from `m10`)

These run after the Output watch.

- `legacy_migrate` feeds `DataMigration.apply` old `BeaconYard_v1` records: a normal one, a second import (ignored), one on top of coins already earned (they add up), a broken one (coins become 0) and none at all.
- `profile_load`, `profile_session_lock` and `profile_save` use ProfileStore's `Mock`, the same store kept in server memory, so they run in any place. They check the template, that a second session for a held key is refused, and that `EndSession` saves what was changed.

## Streaming check (from `m14`)

`streaming_on` (client) checks that `Workspace.StreamingEnabled` is on and the minimum radius covers the whole yard (at least 100 studs). Client code must never assume a part is there: the HUD, the sparks and the rotors look parts up by tag or with `FindFirstChild`, and do nothing when they are missing.

## Localisation check (from `m14`)

`localization_table` compares `LocalizationService.BeaconStrings` (built from `src/locale/Strings.csv`) with the English templates in `ShopLabels`: the same keys and the same Source text. It also asks a French and a Spanish Translator for three sentences, so a column that is empty or misaligned fails. Adding a string means adding it to both places, and this check is what catches forgetting one.

## Event flag checks (from `m14`)

- `event_flag_rules`: `FlagService.multiplier` with every kind of bad value (nothing, the string "yes", a text number, 99, 0.2). Only the boolean true is on, and the number is clamped to `Config.EVENT_MAX_MULTIPLIER`.
- `event_flag_live`: sets `scrap_rush` and `scrap_rush_multiplier` with `ConfigService:SetTestingValue`, which only this server sees, refreshes the snapshot, then clears the values and expects it back to what it was. `windowedMultiplier` also reads the published `scrap_rush_window`, so the test first asks `FlagService.windowState` (`unset`, `active`, `upcoming`, `past` or `malformed`, against `os.time()`). Unset or active: it expects the multiplier to be 3. Upcoming, past or malformed (for example text dates, which `LiveFlags.window` rejects): the multiplier must stay 1, the test passes and prints a `TEST NOTE` naming the state and the window. It does not set a testing value for the window, because the docs show `SetTestingValue` with plain values only. SKIP when Experience Configs did not load in this place.

## Scale checks (from `m15`)

`scale.luau` runs after the round checks, in the same Play session:

- `boot_order`: the loader booted the services (the Server script's `BootOrder` attribute lists `CombatService` and `MapBuilder`) and the wrench is in `StarterPack`, which `CombatService.init` put there before any start ran.
- `leak_scope`: 200 made-up players join and leave `PlayerScopes`. Every cleanup added to their Trove runs once and no Trove is left.
- `content_config`: `Config` reads its prices and enemy stats from `Shared/data`.
- `state_sync`: `PlayerState` holds the same coins as leaderstats, one added coin becomes a `coins` op, and the next Heartbeat sends it as one diff. `state_zone`: the player's zone is filled in from `zones.json`.
- `net_meter`: `NetMeter` has seen `PlayerState` and `DroneStream` traffic.
- `remote_guard`: `RemoteGuard.check` refuses an unknown shop item, an extra argument, a NaN swing and a burst of ten `StateSync` requests. Each refusal prints one `[Guard]` line.
- `strike_merge`: a strike another server published for this player is merged into `StrikeService`'s record. It is a weight-1 strike and expires after ten minutes; with `Config.STRIKES_ENFORCE` false it never acts.
- `streaming_modes`: `Yard.Beacon` is `Persistent`.
- `drone_authority`: no part tagged `Drone` exists on the server, `ReplicatedStorage.DroneState` exists, every drone history holds at most 62 samples, and `DroneService.sentTime` returns nil for a NaN, a string or a fraction past 1.
- `swing_seen_args`: `RemoteGuard` accepts a `Swing` with a seq and a fraction of 0.5 and refuses a fraction of 2.

The client half adds `store_sync` (the client `Store` holds the server's coins and round) and `drone_stream_order` (`DroneClient` ignores an older packet across the 16-bit sequence wrap).

The load harness is not part of the suite. In Play, run `game.ServerScriptService.RunLoadTest:Invoke(50, 40, 20)` from the server command bar (bots, crawlers, seconds). It spawns that many R15 bots tagged `LoadBot` and crawlers, sets the `LoadTest` workspace attribute, prints the `FrameBudget.report` table (p50, p95, budget, OVER) and removes everything. `Frame` is the server's work per frame (`Stats.HeartbeatTime`), not the time between frames; `FrameInterval` shows that pacing as `info` and is never OVER. It needs the network to build the bot body. `docs/perf-budget.md` says how to read the table.

`scale.luau` also has `crawler_sense`: `SenseActors` holds 8 Actors, and an unpinned crawler with a `LoadBot` model 18 studs away (while `LoadTest` is true) goes to Chase within 3 s. It needs Play; the Actors cannot run outside Studio.

## Design checks (from `m16`)

`design.luau` runs after the scale checks:

- `wave_advanced` (in `init.luau`, with the round checks): starting a drill moves `DrillNumber` up by exactly one.
- `drill_counted`: the drill earlier in the suite set `DrillNumber` (the wave number `RoundService` gave `WaveCurve`) and counted in the profile.
- `upgrade_buy` and `upgrade_price_curve`: the test gives the next Wrench tier's price, buys it, checks the coins, the damage and the replicated tier, then puts the tier back. The price is the curve's.
- `rebuild_locked`: below the required tier the Rebuild is refused and takes nothing.
- `rebuild_keeps_bought_coins`: with 300 coins of which 50 are bought, a spend of 100 leaves the 50 bought coins alone, a spend of 180 dips into them, and a Rebuild keeps exactly the bought coins (replicated as `boughtCoins`). The test restores the profile afterwards.
- `quest_board`: today's profile has three different dailies and one weekly for the current UTC day and week keys, and PlayerState shows all four. `quest_claim`: one event of the right kind finishes the first daily, which pays once (the test takes the reward back).
- `streak_started` (the streak counts on a drill survived, not on join: the test calls `QuestService.visit`, the call the `drill_survived` event makes, and a second call the same UTC day answers `same_day`; the count and `streakGraceReady` are replicated; a first visit of the day pays the small StreakBonus, which the test keeps), `coop_prompts` (the two Pull prompts, hold 0.3 (compared with a tolerance: Roblox stores 0.30000001192092896) and about 40 studs apart, are on only with two or more players and no drill running), `coop_solo` (alone, a lever pull says the repair needs two players), `offer_quiet` (a comfortable win offers nothing: `afterDrill` is the handler of `RoundService.drillEnded`, which fires at Cooldown), `ftue_step` (owns its state: it saves the profile step and the attribute, sets step 1 in the profile, the attribute and PlayerState, checks they agree and that `FtueHintDelay` is a number from 3 to 30, then restores them, so it does not depend on the checks before it), `swing_relay` (with no swing animation id, an accepted swing reaches every other player through `SwingSeen` and never the swinger, and a rejected swing reaches nobody; the check reads the relay through `CombatService.setRelayProbe`; SKIP when a real animation id is set) and `offer_robux_arm_off` (with `Config.OFFER_ROBUX_ARM` false, a near miss that would be a Coin Pack offers nothing, reason `robux-arm-off`).

The client half adds `swing_seen_arc` (`CombatClient.playSeen` on a stand-in character with a Wrench: the Grip turns, then returns to where it was), `hit_feel_once` (`CombatClient.confirm`: a confirmed hit plays once; a repeated id plays nothing and a malformed message is dropped), `hit_stop_drone_hold` (a confirmed drone hit makes `DroneClient.holding()` true; skipped under Reduced motion), `progress_panel` (the panel no longer lists the quest board), `quest_gui` (BeaconQuests has the streak line and four quest rows), `ftue_client` (BeaconFtue exists, and a player at step 5 sees no hint and no beam) and `offer_banner` (the hidden banner has the copy, Open shop and Close, and no Buy button) and `offer_banner_copy` (the Shield line names its coin price and no Robux; an unknown kind shows nothing).

Not covered by a playtest, so try them in Studio (Test, 2 players): another player's wrench swing on your screen (two players, no swing animation id: the arc plays on their wrench too); a lever another player pulled within 1.5 s answers "That lever is already held" and keeps the first pull, and the held lever part has `LeverHeldUntil` and a lit `HeldGlow` that ends with the window; the Rebuild button in the J panel opens "Rebuild the yard?" with Cancel selected on a gamepad, and only "Rebuild" rebuilds; the wave number starts again at 1 after the server empties or sits idle for 600 s.

## Live checks (from `m17`)

`live.luau` runs after the design checks:

- `flag_start_fast`: `FlagService.start` returned in under 1 second (the config loads in its own thread; the Loader prints the same time as `FlagService ... start`).
- `live_flag_defaults` (only without Experience Configs): every kill switch is on and numbers have their defaults.
- `season_calendar`: the calendar picks `rush-1` on its weekend and no beat between beats. SKIP when this experience's configs force or stop the season.
- `metrics_snapshot`: `MetricsFeed.snapshot()` is complete enough for the dashboard.
- `kill_switch_shop` and `season_forced` need Experience Configs: `shop_enabled=false` (a testing value only this server sees) blocks a Shield purchase in one config read and stops a client ShopBuy at RemoteGuard (reason `off`, with the "Shop is paused for maintenance" toast), and `season_beat=rush-1` forces the beat at x2 into PlayerState. Both clear their values.

- `season_switch_s02` needs Experience Configs: `season_s02_enabled=false` (a testing value) turns off only Season 2 (`FlagService.seasonEnabled("s02")`), while `seasonEnabled()` (Season 1) and a season with no switch stay on. It clears its value.
- `ftue_arm`: the player's `ftue_beam_hint` arm is one of the two values. `season_track_xp`: one season XP reaches PlayerState while the switch of `Config.SEASON_ID`'s season (`season_s01_enabled` today) is on; `SeasonService.addXp` asks `FlagService.seasonEnabled(Config.SEASON_ID)`, so a Season 2 track follows `season_s02_enabled` (Studio: set `Config.SEASON_ID = "s02"` and `season_s02_enabled=false` to see it stop; the pure rule is specced in `LiveFlags.spec` as `LiveFlags.seasonRuns`).

- `onboarding_reset`: `TestHooks.resetOnboarding` (the code behind `ServerScriptService.ResetOnboarding`) puts a player at step 5 with 4 drills back to step 0 and 0 drills, in the profile, the `OnboardingStep` attribute and PlayerState; the check restores the old values after.

The client half adds `season_banner`.

Replay the FTUE on one account (Studio only; the game has no staging place): invoke `game.ServerScriptService.ResetOnboarding:Invoke()` from the server command bar (no argument is the first player; a Player, name or UserId works), then stop and rejoin. To test an arm, set `game:GetService("ConfigService"):SetTestingValue("ftue_beam_hint", "beacon_only")` (or `"pad_then_beacon"`) before you rejoin; in a private server, set the Experience Config value instead. `PlayerState.get(player).ftueVariant` shows the arm.

Not covered by a playtest, so try them in Studio: `RestartNotice` (from the command bar run `require(game.ServerScriptService.Server.RestartNotice).schedule(os.time() + 300)`: everyone sees "Server restarting for an update in 5 min", and again at 1 min left; a player who joins in the meantime sees it about 5 s after joining; the real event fires only for a published release with a delayed restart) and profile patches (a published place with API access: store a patch with `scripts/write-profile-patch.mjs --send` on a test account, join, and expect the coins to change once and `profile_patch_applied` in the logs; join again and expect no second change).
## War-game challenge (from `m17`)

`pro-capstone-wargame` is a challenge test, not a playtest: it runs the pure `SeasonWarGame` over the learner's `work/season_actions.luau` (a table of actions per day, or a strategy function) and reports each named check. The seed comes from the first Studio player's UserId, so which coin item ships the bad price, whether the FTUE arm wins and whether the ads pay back differ per learner; the test prints `WARGAME seed N`. Studio: `game.ServerScriptService.RunGameTests:Invoke("pro-capstone-wargame", "pro-capstone-wargame")`. Outside Studio, `lune run scripts/lune/check-wargame` runs the same test against the reference strategy (no player, so the default seed), and `lune run scripts/lune/season-wargame --seed N` prints the dashboards.

The test plays the learner's Season 2: the `s02` rows of `season.json` (SeasonWarGame.fromSeasonRows, after SeasonPlan checks them), the experiment flag and arm from the overlapping `experiments.json` row (a two-arm string flag such as `ftue_beam_hint`; any other flag fails `input_valid`) and the Shield price from `items.json`. Problems fail the test as `season_valid` (`WARGAME season s02 is not valid: ...`) and the game does not run; with no `s02` rows it plays the stock draft. `season-wargame --season <file> [--season-id ID]` does the same for a JSON file of rows (sample: `scripts/lune/wargame-samples/season2.json`), and `check-wargame` covers a valid file, an invalid one and the stock draft. Browser bundle: `dist/season-wargame.luau` is committed and generated (`lune run scripts/lune/bundle-wargame`; `--demo` also writes `build/season-wargame.demo.luau`); `scripts/check-wargame-browser.mjs` fails when it is stale and compares `preview(actions, seed, lastDay, rows)` with `season-wargame --season`. The economy incident opens on the first rush day of the played season (`d05-rush-starts` in the stock draft, `d01-no-rush` when there is none); `check-wargame` plays the reference strategy on `season2.json`, a copy with the rush from day 8 and a copy without a rush.

## Checks that can skip

`datastore_roundtrip`, `receipt_idempotent` and `receipt_saved_with_coins` need a published place with Studio access to API services, and they print `TEST SKIP` when ProfileStore has no DataStore access. `datastore_roundtrip` saves the live profile, reads it back with `ProfileStore:GetAsync`, and checks that the legacy import ran. `receipt_idempotent` also needs `COIN_PACK_PRODUCT_ID` in your `Ids.local.luau`. It calls `MonetizationService.process` twice with a made-up purchase id, so no Robux are spent: the coins arrive once and both calls return `PurchaseGranted`. `receipt_saved_with_coins` then reads the saved profile and checks that the purchase id is in it once, that the saved coins match the live ones (one record, one save), and that no old `r_<purchaseId>` row was written. `receipt_rules` needs no DataStore: it runs the pure `ReceiptRules` (grant once, repeat grants nothing, the list keeps the last 50, a failed save is undone).

## Track B check (from `m17`)

`challenges/track-b-rescue.luau` is not in the suite. Run it in Play with `RunGameTests:Invoke("track-b-rescue", "track-b-rescue")`. It runs `RunLoadTest:Invoke(50, 40, 20)` (needs the network), then reads `NetMeter.report()`, then joins and releases 300 fake players through `PlayerScopes`. Checks: `load_budgets` (every system in `Config.FRAME_BUDGETS_MS` is listed and its p95 is at or under budget), `receive_rate` (the summed per-player rate is under 15 KB/s) and `soak_leaks` (at most 2% of the scopes are still held). It passes on the healthy game and fails on the `track/b-swarm-rescue` starter. Not run in Studio by the agent that wrote it.

## Track C starter (this branch)

There is no Studio playtest for the exchange. The pure part has a spec (`unit/specs/ExchangeMail.spec.luau`), the ledger is graded by `challenges/track-c-redteam.luau` (mock store, `lune run scripts/lune/run-challenge track-c-redteam exchange_ledger`), and `TRACK_C.md` lists a two-player test in Studio for the real DataStores. While the ledger is the stub, `ExchangeService` prints one `[Exchange]` line and does nothing else.
