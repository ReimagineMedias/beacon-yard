# Challenges

Each challenge has a written solution in `solutions/`. Most also have a Luau test. Try the change before you read the solution.

Start from `m14-ship` unless the row names a different tag. The [milestone list](../README.md#milestones) gives the course order. Superseded tags are archived under `legacy/*`.

| Challenge | Starts from | What you change |
|---|---|---|
| `platform` | `m14-ship` | Camera zoom limits on StarterPlayer in the project file |
| `data-model` | `m03-coins-count` | A `ReplicatedStorage.Config` folder in the project file |
| `rojo-and-git` | `m03-coins-count` | A new server module that Rojo syncs live |
| `setup` | `m14-ship` | A `Shared.SetupCheck` module that Rojo syncs from disk |
| `toolchain` | `m03-coins-count` | A Wally package and a module that uses it |
| `playtesting` | `m03-coins-count` | A server-only attribute set at boot |
| `debugging` | `m04-two-sides` | Fix the 12-stud payout rule in a learner file with a breakpoint |
| `ai-assisted-dev` | `m05-the-round` | A shared module, written with an AI assistant, that returns the Idle HUD label |
| `team-workflow` | `m14-ship` | A CODEOWNERS-style matcher in `work/code_owners.luau`: the last matching rule wins |
| `ecosystem-tools` | `m14-ship` | The caret, tilde and exact version rules of Wally and Cargo in `work/version_req.luau` |
| `deploy` | `m14-ship` | A ref-to-place rule, a publish-operation reader and a test verdict in `work/deploy_plan.luau` |
| `building-in-studio` | `m14-ship` | A hand-painted grass hill and a Negate-and-Union arch, saved in the place |
| `analytics` | `m06-drone-wrench` | Log `round_ended` once when the phase returns to Idle |
| `animation` | `m14-ship` | One animation track per Animator, and a priority and weight rule for one joint, in `animation_work.luau` |
| `audio-vfx` | `m06-drone-wrench` | Busier lamp motes while the drill is active |
| `audio` | `m14-ship` | Mix rules in `work/audio_mix.luau`: buses and a clamped cue volume |
| `automated-tests` | `m06-drone-wrench` | Fix a flaky shield check in a learner file |
| `boot-order` | `m06-drone-wrench` | Mark that the wrench starts before the map is built |
| `client-server` | `m06-drone-wrench` | A server-created part under the yard |
| `coins` | `m06-drone-wrench` | A 15-coin BonusCoin with its own respawn timer |
| `custom-character-controllers` | `m14-ship` | A server sanity check on reported moves in `work/move_check.luau` |
| `datastores` | `m14-ship` | A daily reward saved through ProfileStore in a published test place |
| `drone` | `m06-drone-wrench` | A stunned drone backs off, then chases again |
| `events-and-tasks` | `m06-drone-wrench` | Record the order of `task.spawn`, `task.defer` and the caller |
| `game-design` | `m14-ship` | An onboarding funnel tracker in `work/onboarding_funnel.luau` |
| `groups-ownership` | `m14-ship` | A group handover checklist in `work/group_handover.luau`: assets to re-own or check, two-step permissions, the smallest deploy role, API key status |
| `input-mobile` | `m06-drone-wrench` | A second action, YardHint, that leaves the wrench binding alone |
| `live-ops` | `m06-drone-wrench` | Decide when old servers can stay up after a data change |
| `live-ops-migration` | `m06-drone-wrench` | A v1 to v2 to v3 profile migration chain in `work/live_ops_migration.luau`: in order, idempotent, unknown fields kept |
| `lobby-and-teleport` | `m14-ship` | Teleport data, batch and retry rules in `work/teleport_data.luau` |
| `luau-basics` | `m06-drone-wrench` | `Config.PAD_COUNT` drives the pad loop |
| `math-3d` | `m14-ship` | Range, direction, facing, chase step and lerp in `work/math_3d.luau` |
| `luau-modules` | `m06-drone-wrench` | Publish the remote count on the Remotes folder |
| `leaderboards-badges` | `m14-ship` | Score, badge and board-row rules in `work/leaderboard_badges.luau` |
| `monetization` | `m14-ship` | A second developer product, tested without creating one. The receipt id is saved in the profile with the coins |
| `monetization-economy` | `m14-ship` | Economy arithmetic in `work/economy_math.luau`: income, rounds to afford, regional floor |
| `ads` | `m14-ship` | Rewarded video rules in `work/ad_reward.luau`: when to offer an ad, one receipt handler for the ad reward and the Coin Pack, the boost multiplier |
| `subscriptions` | `m14-ship` | The Yard Crew daily stipend and the Scrap Rush season track in `work/season_track.luau`: tiers, claims, mid-season members, season rollover |
| `npc-pathfinding` | `m14-ship` | The crawler state table and a re-path throttle, in `npc_pathfinding_work.luau` |
| `oop-and-types` | `m06-drone-wrench` | Record whether the DataStore opened |
| `oop` | `m14-ship` | A `Cooldown` class in `oop_work.luau`, pure Luau |
| `luau-types` | `m14-ship` | A typed `parseItem` and a generic `firstWhere` in `luau_types_work.luau`, pure Luau |
| `open-cloud-automation` | `m14-ship` | The Open Cloud entry URL and a profile summary in `work/profile_reader.luau` |
| `http-and-secrets` | `m14-ship` | Retry, backoff, a bounded queue, a request budget and a round summary with no player data, in `work/backend_outbox.luau` |
| `architecture-at-scale` | `m14-ship` | A service loader in `work/service_loader.luau`: dependencies first, a stable order, cycle and unknown-dependency errors, roots, and init before start with injected deps |
| `lifetimes-and-leaks` | `m14-ship` | A Signal, a newest-first cleanup scope and one scope per player in `work/player_scope.luau`, proven by 200 fake joins and leaves |
| `state-and-replication` | `m14-ship` | Diff and apply for one server-owned state per player, and a client store with snapshots, sequence numbers and per-key listeners, in `work/player_state.luau` |
| `data-driven-content` | `m14-ship` | A validator for items and enemies as data, a hits-to-kill design rule and a generated `ItemId` type, in `work/content_rules.luau` |
| `parts-and-world` | `m06-drone-wrench` | A glass awning above the shop |
| `performance` | `m06-drone-wrench` | Count the yard's particles per second |
| `physics` | `m06-drone-wrench` | A second rope on anchored pegs |
| `players-teams-chat` | `m06-drone-wrench` | A Spectators team that is not auto-assigned |
| `procedural-generation` | `m14-ship` | A seeded, chunked scrap field in `work/scrap_field.luau` |
| `publishing` | `m06-drone-wrench` | Publish privately and record your ids |
| `remotes` | `m06-drone-wrench` | A Ping remote that the server answers |
| `round-loop` | `m06-drone-wrench` | An Overtime phase between Active and Cooldown |
| `security` | `m06-drone-wrench` | Rate-limit the shop remote |
| `social-growth` | `m14-ship` | Invite, referral, notification and event rules in `work/social_rules.luau`: when to offer an invite, when a referral pays, the Open Cloud notification body |
| `studio-plugins` | `m14-ship` | A Yard Ruler plugin that marks the midpoint of two parts |
| `studio-tour` | `m06-drone-wrench` | A marker part that MapBuilder rebuilds on every Play |
| `ugc-avatars` | `m14-ship` | A pre-upload accessory check in `work/accessory_check.luau` |
| `ui` | `m14-ship` | A mute button in the existing settings panel |
| `ui-design` | `m14-ship` | Contrast ratio and pixel-to-scale rules in `work/ui_design.luau` |
| `console-vr` | `m14-ship` | Gamepad dead ends, TV text size and the TV-safe area in `work/console_nav.luau` |
| `ui-react` | `m14-ship` | The shop reducer and label in `work/ui_react.luau`, no React needed |
| `world-building` | `m06-drone-wrench` | A canopy above the beacon |
| `wrench` | `m06-drone-wrench` | A wrench charge timed by the server |
| `input-remap` | `m07-feel` | A second gamepad button for the swing, changed in `Controls.luau` only |
| `input-actions` | `m14-ship` | `Controls.luau` moved from ContextActionService to the Input Action System, with the same four actions |
| `accessibility` | `m07-feel` | A HighContrast option the server stores as a player attribute |
| `unit-tests` | `m14-ship` | Fix three pure rules (`trySpend`, wrench damage, round phases) that unit tests call |
| `parallel-luau` | `m14-ship` | Say which operations may run in parallel, and split jobs fairly across actors |
| `mobile-budgets` | `m14-ship` | Texture memory by pixel count, streaming radii, and what streaming can hide |
| `safety-compliance` | `m14-ship` | Policy gates that fail closed when PolicyService gives no answer |
| `localization` | `m14-ship` | The Cooldown line through a translator key with a parameter, tested with a fake translator |
| `marketing` | `m14-ship` | Thumbnail play through rate, a winner rule that waits for enough impressions, and a LaunchData check in `marketing_work.luau` |
| `career` | `m14-ship` | Group payout splits and a Developer Exchange check in `career_work.luau` |
| `experiments-and-alerts` | `m14-ship` | A per-player price guard, an experiment decision and an alert rule in `work/experiment_rules.luau` |
| `producing-a-live-game` | `m14-ship` | A roadmap cut to fit and a launch verdict written before the playtest, in `work/launch_plan.luau` |
| `exploit-ops` | `m14-ship` | Strike weights, a suspicion score over a time window, a kick and ban ladder and a ban request that follows the messaging rules, in `work/exploit_watch.luau` |
| `player-data-ops` | `m14-ship` | A support restore that takes nothing away, a live-session write guard, RTBF templates and a Right to Erasure payload reader, in `work/data_ops.luau` |
| `profilestore` | `m10-memory` | A new saved field that `Reconcile` adds to old profiles |
| `migration` | `m10-memory` | Legacy coins that were saved as text |
| `analytics-funnel` | `m12-money` | An OpenedShop onboarding step between SurvivedDrill and FirstPurchase |
| `badges` | `m12-money` | A Shield Save badge that reuses the award rules |
| `rotor-spin` | `m13-art-pass` | Drone rotors that spin faster as the drone is hurt |
| `textures-pbr` | `m14-ship` | A `beacon_yard_corrugated` MaterialVariant from a CC0 set, worn by a yard part |
| `art-tools-alternatives` | `m13-art-pass` | A one-page pipeline sheet for the crawler (checklist, no Luau test) |
| `pbr-textures` | `m13-art-pass` | A fifth CC0 MaterialVariant, with its source recorded (checklist, no Luau test) |
| `crawler-costs` | `m08-crawler` | Material costs so the crawler treats the pads as a last resort |
| `crawler-backoff` | `m08-crawler` | Exponential backoff after failed paths, in `crawler_backoff_work.luau` |
| `react-pluralize` | `m09-react-shop` | "1 coin" instead of "1 coins", in the pure label functions |
| `react-title` | `m09-react-shop` | A component whose text follows its props, in `work/react_title.luau` |
| `place-role` | `m11-two-places` | A third place, Practice, added to `PlaceRole.resolve` |
| `match-priority` | `m11-two-places` | Queue priority for failed-teleport retries and pass owners, in `match_priority_work.luau` |
| `flag-schedule` | `m14-ship` | A start and end time for the event flag, in `flag_schedule_work.luau` |
| `localize-german` | `m14-ship` | A German column in `Strings.csv` |
| `capstone_daily`, `capstone_drone`, `capstone_leaderboard`, `capstone_pass`, `capstone_receipt` | `m06-drone-wrench` | Capstone projects. You edit the matching file in `work/` |
| `capstone_mobile`, `capstone_lobby` | `m14-ship` | Capstone projects. You edit the matching file in `work/` |
| `capstone_swarm`, `capstone_daily_profile`, `capstone_cosmetic_trail`, `capstone_catalog`, `capstone_party_queue`, `capstone_ship` | `m14-ship` | The capstone on the finished game: a drone swarm, a daily reward in the profile, a cosmetic trail pass, a product catalog, a party queue and a staging ship check |
| `typecheck` | `m14-ship` | Break the type check on purpose and read each error (checklist, no Luau test) |
| `blender-to-roblox` | `m14-ship` | Import your own coin mesh, set `COIN_MESH_ID` in `Ids.local.luau`, run `gen-assets` and rebuild so `Assets.Coin` exists |
| `blender-rigging` | `m14-ship` | Rig the drone in Blender and save `DroneRig` with a bone tree the test can read |
| `blender-basics`, `textures-and-ai`, `ci` | `m06-drone-wrench` | Checklists with no Luau test, only a solution |
| `prototype-and-blockout` | `m14-ship` | Blockout sightline, choke-width, zone reachability and kiting-loop checks in `work/blockout_check.luau` |
| `economy-design` | `m14-ship` | Expected Value, daily sources, 30-day economy simulation and target-band rules in `work/economy_sim.luau` |
| `progression-design` | `m14-ship` | Linear/poly/exp progression curves, pacing checks and Rebuild the Yard prestige rules in `work/progression_curves.luau` |
| `network-budget` | `m14-ship` | A bit-packed drone snapshot and client interpolation in `work/drone_packet.luau`: 10 bytes for one drone, 253 for forty, yaw the short way round |
| `liveops-calendar` | `m14-ship` | Event schedule windows, multiplier clamps, overlap checks, QA gates and KPI lift math in `work/liveops_calendar.luau` |
| `incidents` | `m14-ship` | A config-driven shop kill switch, severity triage, version rollback rules and Friday 5 PM recovery order in `work/incident_ops.luau` |
| `pro-capstone` | `m17-live-season` | Part 1 deliverable: Season 2 on m17 (season id `s02`, its beats, its track, one progression lever, one FTUE arm), checked by `lune run scripts/check-data` and this test: season config validation (14 to 60 days with an FTUE experiment), the experiment decision from confidence intervals (hold, revert, ship, keep) and a blameless post-mortem checklist in `work/pro_capstone.luau`. The fixture's experiment is `ftue_beam_hint` from `pad_then_beacon` to `beacon_only`, killed by `season_s02_enabled` |
| `pro-capstone-wargame` | `m17-live-season` | Your actions, or a strategy that reads the dashboards, for the 14-day war-game on your own Season 2 (the `s02` rows of `season.json`, checked by `SeasonPlan`; a stock draft without them) in `work/season_actions.luau`: an FTUE spike and the right final experiment call, a rush that inflates coins, a SEV-1 bad price (kill switch, fix, scope, restart, kick, repair, post-mortem) and an ad campaign judged after the creator share. The seed comes from your UserId |
| `track-b-rescue` | `track/b-swarm-rescue` | Capstone Track B, a Studio check on the deliberately slow branch: fix the drones, the crawlers, a scope leak and the HUD until `RunLoadTest` is inside `Config.FRAME_BUDGETS_MS`, a player receives under 15 KB/s and a join and leave soak leaves nothing behind. It passes on `m17-live-season` and fails on the starter until fixed |
| `track-c-redteam` | `track/c-exchange` | Capstone Track C: an exchange ledger (`list`, `claim`, `settle`) in `work/exchange_ledger.luau` that survives eight red-team vectors on a mock DataStore: a disconnect mid-commit, a cross-server steal, a double confirm, bad numbers, an offer swap, a receipt replay, overflow and a restricted region. It is pure, so it also runs from `m14-ship` |
| `designing-for-groups` | `m14-ship` | The two-lever beacon repair and a capped crew goal in `work/coop_rules.luau`: two different players, a 1.5 s window, no solo repair |
| `security-at-scale` | `m14-ship` | Token-bucket remote wrapper, kill switches, cross-server strike merge and Device Trust policy in `work/security_guard.luau` |
| `testing-at-scale` | `m14-ship` | Migration fixture corpus checks, two-server session lock simulator, soak heap/p95 gate and cloud CI log parser in `work/test_harness.luau` |
| `team-tooling` | `m14-ship` | Shared zone validator, safe ChangeHistory recording wrapper, hash-based asset upload planner and sorted manifest renderer in `work/team_tooling.luau` |
| `retention-design` | `m14-ship` | UTC day/week rollovers, deterministic daily quest rotation, idempotent claims and a forgiving streak with a 1-day grace window in `work/retention_rules.luau` |
| `ftue` | `m14-ship` | Five-step FTUE state machine, returning-player skip, timed hint delay and funnel leak finder in `work/ftue_machine.luau` |
| `game-feel` | `m14-ship` | Server-confirmed hit feedback planner, duplicate hit suppression, 60 ms hit stop, reduced-motion shake gate and pitch spread in `work/feel_rules.luau` |
| `difficulty-and-balance` | `m14-ship` | Integer hits-to-kill breakpoints, first-hit-at-t0 TTK, sawtooth wave curves with caps and telemetry band checks in `work/balance_curve.luau` |
| `monetization-design` | `m14-ship` | One near-miss offer in `work/offer_rules.luau`: never mid-drill, capped per session, Shield for coins before the Coin Pack, calm copy |
| `server-authority` | `m14-ship` | A rewind buffer in `work/rewind_buffer.luau`: one second of positions per target, a clamped rewind time and a ray-against-sphere hit test, so a lagged swing is judged where the target was |
| `big-worlds` | `m14-ship` | Who receives a drone's snapshots in `work/relevance.luau`: linked zones only, ground-plan distance, and a 120 to 140 stud hysteresis band |
| `server-at-scale` | `m14-ship` | A per-system frame budget judged at the 95th percentile, and crawler sensing split into batches that matches the serial answer, in `work/frame_budget.luau` |

## How a challenge module works

Rojo maps this folder to `ReplicatedStorage.GameTests.challenges`, so `challenges/<name>.luau` becomes `GameTests.challenges.<name>`. The module returns a table:

```lua
{
	name = "playtesting",
	milestone = "m03-coins-count",
	run = function(ctx)
		ctx.expect("playtesting_mode", ok, "expected Server mode")
	end,
}
```

Report each check through `ctx.expect` when provided; a direct `run(nil)` still prints the verdicts without generating a code. Learner files (`work/*.luau` and the top-level `*_work.luau`, `*_branch.luau` and `*_record.luau` files) are what a challenge test reads. You edit those, not the test.

The `drone`, `security` and `round-loop` solutions also edit `tests/init.luau`, because the new behaviour breaks an old assertion. That edit still passes on the stock game.

## Start a challenge

1. Create a worktree with `git worktree add -b challenge/my-challenge ../yard-challenge m14-ship`. Substitute the tag in the table if your row names an earlier one.
2. In the challenge checkout, build the place and connect the Rojo plugin in Studio. Follow the [setup steps](../README.md#start-a-challenge).
3. Make the change and run the lesson's check. Checklist challenges list what to verify. For a Studio test on `m14-ship`, use the command below.

## Get a pass code in Studio

Press Play and wait for your character to spawn. Run the lesson's command in the server command bar.

```lua
game.ServerScriptService.RunGameTests:Invoke("<test>", "<challenge id>")
```

The first argument selects the module in `challenges/`. The second is the challenge ID from the course site. If you omit it, the runner uses the test name as the ID. Calling `RunGameTests:Invoke()` with no arguments runs the regular server playtest suite.

For a client test, switch to the client command bar and use the client runner. For example, the settings menu challenge uses this command.

```lua
require(game.ReplicatedStorage.GameTests.RunChallenge)("ui", "ui-settings-menu")
```

Read `TEST PASS` and `TEST FAIL` in Output. When all checks pass, the runner prints `PASS CODE: BY-XXXX-XXXX`. Paste the `BY-XXXX-XXXX` part into the challenge on the course site. The code is public and depends only on the challenge ID.

Earlier tags predate the Course Runner. If your row calls for one, see the lesson and its solution for that tag's test instructions.

## Check pass-code parity

Run `node scripts/check-challenges.mjs --pass-codes`. The parity check needs the course checkout with its site dependencies installed, and a built `luau-runner` checkout. It looks for `../roblox-dev-masterclass` and `../.staging/luau-runner` by default; set `COURSE_REPO` and `LUAU_RUNNER` to use other paths.
