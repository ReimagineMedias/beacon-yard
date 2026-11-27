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

It checks the HUD, the UI scale of every screen, the actions bound on keyboard, gamepad and touch (`swing_action`, `zoom_action`, `settings_action`), and `large_text`: it asks the server to turn Larger text on, checks that the HUD's coin label grew, then turns it off again.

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
- `event_flag_start_fast`: `FlagService.start` returned in under 1 second (the config loads in its own thread), and the multiplier is the default 1 while there is no snapshot.
- `event_flag_live`: sets `scrap_rush` and `scrap_rush_multiplier` with `ConfigService:SetTestingValue`, which only this server sees, refreshes the snapshot, expects the multiplier to be 3, then clears the values and expects it back to what it was. SKIP when Experience Configs did not load in this place.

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

## Checks that can skip

`datastore_roundtrip`, `receipt_idempotent` and `receipt_saved_with_coins` need a published place with Studio access to API services, and they print `TEST SKIP` when ProfileStore has no DataStore access. `datastore_roundtrip` saves the live profile, reads it back with `ProfileStore:GetAsync`, and checks that the legacy import ran. `receipt_idempotent` also needs `COIN_PACK_PRODUCT_ID` in your `Ids.local.luau`. It calls `MonetizationService.process` twice with a made-up purchase id, so no Robux are spent: the coins arrive once and both calls return `PurchaseGranted`. `receipt_saved_with_coins` then reads the saved profile and checks that the purchase id is in it once, that the saved coins match the live ones (one record, one save), and that no old `r_<purchaseId>` row was written. `receipt_rules` needs no DataStore: it runs the pure `ReceiptRules` (grant once, repeat grants nothing, the list keeps the last 50, a failed save is undone).
