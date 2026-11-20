# Challenges

Each challenge is a small change to the game, a test that fails until you make it, and a written solution in `solutions/`. Some challenges have a checklist instead of a test. Try the change before you read the solution. Calling `RunGameTests` with no arguments still runs the regular playtest suite, not the challenges.

Every challenge starts from a milestone tag. Check that tag out (or any later one) before you begin. One exception: `m10-memory` replaces the hand-rolled DataService with ProfileStore, so `datastores` and `ui`, which call its `claimUser`, need `m06-drone-wrench` or any tag up to `m09-react-shop`. The module's header and its `milestone` field name the tag too.

| Challenge | Starts from | What you change |
|---|---|---|
| `platform` | `m03-coins-count` | Camera zoom limits on StarterPlayer in the project file |
| `data-model` | `m03-coins-count` | A `ReplicatedStorage.Config` folder in the project file |
| `rojo-and-git` | `m03-coins-count` | A new server module that Rojo syncs live |
| `setup` | `m03-coins-count` | A `Shared.SetupCheck` module that Rojo syncs from disk |
| `toolchain` | `m03-coins-count` | A Wally package and a module that uses it |
| `playtesting` | `m03-coins-count` | A server-only attribute set at boot |
| `debugging` | `m04-two-sides` | Fix the 12-stud payout rule in a learner file with a breakpoint |
| `ai-assisted-dev` | `m05-the-round` | A shared module, written with an AI assistant, that returns the Idle HUD label |
| `team-workflow` | `m06-drone-wrench` | A CODEOWNERS-style matcher in `work/code_owners.luau`: the last matching rule wins |
| `ecosystem-tools` | `m06-drone-wrench` | The caret, tilde and exact version rules of Wally and Cargo in `work/version_req.luau` |
| `deploy` | `m06-drone-wrench` | A ref-to-place rule, a publish-operation reader and a test verdict in `work/deploy_plan.luau` |
| `building-in-studio` | `m06-drone-wrench` | A hand-painted grass hill and a Negate-and-Union arch, saved in the place |
| `analytics` | `m06-drone-wrench` | Log `round_ended` once when the phase returns to Idle |
| `animation` | `m06-drone-wrench` | One animation track per Animator, and a priority and weight rule for one joint, in `animation_work.luau` |
| `audio-vfx` | `m06-drone-wrench` | Busier lamp motes while the drill is active |
| `audio` | `m06-drone-wrench` | Mix rules in `work/audio_mix.luau`: buses and a clamped cue volume |
| `automated-tests` | `m06-drone-wrench` | Fix a flaky shield check in a learner file |
| `boot-order` | `m06-drone-wrench` | Mark that the wrench starts before the map is built |
| `client-server` | `m06-drone-wrench` | A server-created part under the yard |
| `coins` | `m06-drone-wrench` | A 15-coin BonusCoin with its own respawn timer |
| `custom-character-controllers` | `m06-drone-wrench` | A server sanity check on reported moves in `work/move_check.luau` |
| `datastores` | `m06-drone-wrench` | A daily reward that is saved with the profile |
| `drone` | `m06-drone-wrench` | A stunned drone backs off, then chases again |
| `events-and-tasks` | `m06-drone-wrench` | Record the order of `task.spawn`, `task.defer` and the caller |
| `game-design` | `m06-drone-wrench` | An onboarding funnel tracker in `work/onboarding_funnel.luau` |
| `input-mobile` | `m06-drone-wrench` | A second action, YardHint, that leaves the wrench binding alone |
| `live-ops` | `m06-drone-wrench` | Decide when old servers can stay up after a data change |
| `live-ops-migration` | `m06-drone-wrench` | A v1 to v2 to v3 profile migration chain in `work/live_ops_migration.luau`: in order, idempotent, unknown fields kept |
| `lobby-and-teleport` | `m06-drone-wrench` | Teleport data, batch and retry rules in `work/teleport_data.luau` |
| `luau-basics` | `m06-drone-wrench` | `Config.PAD_COUNT` drives the pad loop |
| `math-3d` | `m06-drone-wrench` | Range, direction, facing, chase step and lerp in `work/math_3d.luau` |
| `luau-modules` | `m06-drone-wrench` | Publish the remote count on the Remotes folder |
| `leaderboards-badges` | `m06-drone-wrench` | Score, badge and board-row rules in `work/leaderboard_badges.luau` |
| `monetization` | `m06-drone-wrench` | A second developer product, tested without creating one |
| `monetization-economy` | `m06-drone-wrench` | Economy arithmetic in `work/economy_math.luau`: income, rounds to afford, regional floor |
| `npc-pathfinding` | `m06-drone-wrench` | The crawler state table and a re-path throttle, in `npc_pathfinding_work.luau` |
| `oop-and-types` | `m06-drone-wrench` | Record whether the DataStore opened |
| `oop` | `m06-drone-wrench` | A `Cooldown` class in `oop_work.luau`, pure Luau |
| `luau-types` | `m06-drone-wrench` | A typed `parseItem` and a generic `firstWhere` in `luau_types_work.luau`, pure Luau |
| `open-cloud-automation` | `m06-drone-wrench` | The Open Cloud entry URL and a profile summary in `work/profile_reader.luau` |
| `parts-and-world` | `m06-drone-wrench` | A glass awning above the shop |
| `performance` | `m06-drone-wrench` | Count the yard's particles per second |
| `physics` | `m06-drone-wrench` | A second rope on anchored pegs |
| `players-teams-chat` | `m06-drone-wrench` | A Spectators team that is not auto-assigned |
| `procedural-generation` | `m06-drone-wrench` | A seeded, chunked scrap field in `work/scrap_field.luau` |
| `publishing` | `m06-drone-wrench` | Publish privately and record your ids |
| `remotes` | `m06-drone-wrench` | A Ping remote that the server answers |
| `round-loop` | `m06-drone-wrench` | An Overtime phase between Active and Cooldown |
| `security` | `m06-drone-wrench` | Rate-limit the shop remote |
| `studio-plugins` | `m06-drone-wrench` | A Yard Ruler plugin that marks the midpoint of two parts |
| `studio-tour` | `m06-drone-wrench` | A marker part that MapBuilder rebuilds on every Play |
| `ugc-avatars` | `m06-drone-wrench` | A pre-upload accessory check in `work/accessory_check.luau` |
| `ui` | `m06-drone-wrench` | A settings menu whose choice is saved |
| `ui-design` | `m06-drone-wrench` | Contrast ratio and pixel-to-scale rules in `work/ui_design.luau` |
| `ui-react` | `m06-drone-wrench` | The shop reducer and label in `work/ui_react.luau`, no React needed |
| `world-building` | `m06-drone-wrench` | A canopy above the beacon |
| `wrench` | `m06-drone-wrench` | A wrench charge timed by the server |
| `input-remap` | `m07-feel` | A second gamepad button for the swing, changed in `Controls.luau` only |
| `accessibility` | `m07-feel` | A HighContrast option the server stores as a player attribute |
| `unit-tests` | `m06-drone-wrench` | Fix three pure rules (`trySpend`, wrench damage, round phases) that unit tests call |
| `parallel-luau` | `m06-drone-wrench` | Say which operations may run in parallel, and split jobs fairly across actors |
| `mobile-budgets` | `m06-drone-wrench` | Texture memory by pixel count, streaming radii, and what streaming can hide |
| `safety-compliance` | `m06-drone-wrench` | Policy gates that fail closed when PolicyService gives no answer |
| `localization` | `m06-drone-wrench` | The Cooldown line through a translator key with a parameter, tested with a fake translator |
| `marketing` | `m06-drone-wrench` | Thumbnail play through rate, a winner rule that waits for enough impressions, and a LaunchData check in `marketing_work.luau` |
| `career` | `m06-drone-wrench` | Group payout splits and a Developer Exchange check in `career_work.luau` |
| `profilestore` | `m10-memory` | A new saved field that `Reconcile` adds to old profiles |
| `migration` | `m10-memory` | Legacy coins that were saved as text |
| `analytics-funnel` | `m12-money` | An OpenedShop onboarding step between SurvivedDrill and FirstPurchase |
| `badges` | `m12-money` | A Shield Save badge that reuses the award rules |
| `rotor-spin` | `m13-art-pass` | Drone rotors that spin faster as the drone is hurt |
| `textures-pbr` | `m13-art-pass` | A `beacon_yard_corrugated` MaterialVariant from a CC0 set, worn by a yard part |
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
| `capstone_daily`, `capstone_drone`, `capstone_leaderboard`, `capstone_mobile`, `capstone_pass`, `capstone_receipt`, `capstone_lobby` | `m06-drone-wrench` | Capstone projects. You edit the matching file in `work/` |
| `capstone_swarm`, `capstone_daily_profile`, `capstone_cosmetic_trail`, `capstone_catalog`, `capstone_party_queue`, `capstone_ship` | `m14-ship` | The capstone on the finished game: a drone swarm, a daily reward in the profile, a cosmetic trail pass, a product catalog, a party queue and a staging ship check |
| `typecheck` | `m14-ship` | Break the type check on purpose and read each error (checklist, no Luau test) |
| `blender-to-roblox` | `m06-drone-wrench` | Import your own coin mesh, set `COIN_MESH_ID` in `Ids.local.luau`, run `gen-assets` and rebuild so `Assets.Coin` exists |
| `blender-rigging` | `m06-drone-wrench` | Rig the drone in Blender and save `DroneRig` with a bone tree the test can read |
| `blender-basics`, `textures-and-ai`, `ci` | `m06-drone-wrench` | Checklists with no Luau test, only a solution |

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

## Get a pass code in Studio

The Course Runner is on `main`; existing milestone tags are unchanged. Use a checkout with the Course Runner and a game state compatible with the challenge. Press Play, switch the command bar to the server, then run the command shown in the lesson. For example:

```lua
game.ServerScriptService.RunGameTests:Invoke("automated-tests")
```

The first argument selects the test module. If the lesson's challenge ID differs from the module name, the command supplies that ID as the second argument. For a test that needs client input or UI, use the client command bar instead. For example:

```lua
require(game.ReplicatedStorage.GameTests.RunChallenge)("rotor-spin", "blender-rigging-2-spin")
```

When every check passes, Output includes `PASS CODE: BY-XXXX-XXXX`. Paste just the `BY-` code into the challenge. The code is a motivational check, not anti-cheat: it is public and depends only on the challenge ID. It does not certify your work.

## Check pass-code parity

Run `node scripts/check-challenges.mjs --pass-codes`. The parity check needs the course checkout with its site dependencies installed, and a built `luau-runner` checkout. It looks for `../roblox-dev-masterclass` and `../.staging/luau-runner` by default; set `COURSE_REPO` and `LUAU_RUNNER` to use other paths.
