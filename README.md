# Beacon Yard

Beacon Yard is the game you build in the Beacon Yard Roblox course. It is a walled yard at dusk. You touch pads to collect coins, start a drill at the beacon, fight a drone with a wrench, and spend coins at the quartermaster. The code is Luau, kept in plain files and synced into Roblox Studio with Rojo.

The repo is a stack of milestones. Each milestone is a git tag that adds one idea to the tag before it, starting from an empty baseplate.

## What you need

- Roblox Studio.
- [Rokit](https://github.com/rojo-rbx/rokit). It installs the versions of Rojo, StyLua, Selene, Wally and Luau LSP pinned in `rokit.toml`.
- The Rojo plugin for Studio. `rojo plugin install` installs the version that matches the CLI.
- Git.
- Node.js 18 or newer, only for the scripts in `scripts/`.

## Run it

Replace `YOUR_REPOSITORY_URL` with the Git URL or local path for your copy. If Rokit asks you to trust a tool, review the pin in `rokit.toml` before approving it.

```sh
git clone YOUR_REPOSITORY_URL beacon-yard
cd beacon-yard
git config core.hooksPath .githooks
rokit install
wally install
rojo build -o beacon-yard.rbxlx
rojo serve
```

1. Open `beacon-yard.rbxlx` in Studio. Starting from the built file keeps a template's own baseplate and spawn out of the yard.
2. In the Rojo plugin, click Connect. The default port is 34872. Edits you save in `src/` now appear in Studio.
3. Press Play.

Place files are git-ignored. Rebuild the place file when you change `default.project.json`, then reopen it.

## Packages

From `m10` the game uses Wally packages. [ProfileStore](https://github.com/MadStudioRoblox/ProfileStore) (`lm-loleris/profilestore`) does the saving. From `m09`, [React-lua](https://github.com/jsdotlua/react-lua) (`jsdotlua/react` and `jsdotlua/react-roblox`, version 17.2.1) draws the shop. `wally.toml` names them and `wally.lock` pins the exact versions. `wally install` downloads server packages into `ServerPackages/` (mapped into `ServerScriptService`) and shared packages into `Packages/` (mapped into `ReplicatedStorage`). Run `wally install` again after you check out a different tag or change `wally.toml`. Without the folder, `rojo build` stops with an error about `ServerPackages`.

`ServerPackages/` (and `Packages/`) are git-ignored, and `wally.lock` is committed. That is the usual layout for Rojo and Wally projects: the lockfile makes every install the same, and the downloaded code stays out of your history. Sleitnick's Knit and RbxUtil and jsdotlua's react-lua ignore their package folders the same way.

## Milestones

The table follows course order. Earlier versions of the tags are archived under `legacy/*`.

| Tag | Adds |
|---|---|
| `m00-baseplate` | Rojo project, tool configs, an empty server and client script, one baseplate |
| `m01-first-parts` | Walls, gates and a spawn, placed by hand in the project file |
| `m02-the-pad` | One coin pad and a Touched script that prints |
| `m03-coins-count` | CoinService, Config, leaderstats and a debounce |
| `m04-two-sides` | Remotes, a HUD, and server checks on what the client may do |
| `m05-the-round` | The beacon, a round state machine, attributes and drill lighting |
| `m06-drone-wrench` | The drone, the wrench, raycasts, tags, saving, the shop, sound and the rest of the core loop |
| `m07-feel` | Shop polish, a sound and particle pass, one input map for keyboard, gamepad and touch, a swing with an Impact marker, and accessibility options |
| `m08-crawler` | A ground NPC that walks around the scrap stacks with PathfindingService, a state machine and re-pathing |
| `m09-react-shop` | The shop screen rebuilt as React components, through the React-lua packages from Wally |
| `m10-memory` | ProfileStore through Wally replaces the hand-rolled DataService, with session locks and a one-time import of the old records |
| `m11-two-places` | A lobby and the yard as two places of one experience: a MemoryStore queue, MessagingService, reserved-server teleports and a leaderboard |
| `m12-money` | A Speed Pass game pass, two badges with safe award rules, an onboarding funnel and coin economy events |
| `m13-art-pass` | A rigged drone whose rotors spin on Motor6D joints, and MaterialVariants from four CC0 texture sets |
| `m14-ship` | Type check in CI, Jest-Lua specs, streaming, a French and Spanish shop, an event flag from Experience Configs, and Open Cloud deploys |
| `m15-scale` | A dependency-ordered boot, player lifetimes, one replicated state, content as validated data, a packed drone stream with lag-compensated hits, one guard for every remote, strikes shared across servers, a load harness, specs on Lune and on Roblox in CI, and a designer plugin |
| `m16-design-pass` | An economy simulated from data, tiered upgrades and a Rebuild loop, a quest board with a forgiving streak, a five-step first-session guide, hit confirm with hit stop, a wave curve, a two-player beacon repair and contextual offers |
| `m17-live-season` | A twelve-week season calendar steered by Experience Configs, kill switches for every feature, an incident runbook and drill, and a launch-day metrics feed with a dashboard command |

To read or run a milestone, check out its tag. A worktree keeps your own branch untouched:

```sh
git worktree add ../yard-m03 m03-coins-count
git diff m02-the-pad m03-coins-count
```

Tags are published once and never move. A fix to an old milestone ships as a new tag such as `v2.1-m03`.

## Tests

Tests run inside a Play session. From `m03` on, the server script exposes a bindable that runs the suite. Press Play, switch the command bar to the server, and run:

```lua
game.ServerScriptService.RunGameTests:Invoke()
```

Output shows `TEST PASS <name>` or `TEST FAIL <name>: <reason>` for each check. The command bar keeps its own `require` cache, so requiring the services from it would give you a second, empty copy. The bindable runs the suite inside the server script's cache instead. [tests/README.md](tests/README.md) has the client half and the details.

## Unit tests

`tests/` is a playtest: it runs inside a Play session with the real services. `unit/` is the other half, fast tests of the plain-function modules (`MatchRules`, `CrawlerBrain`, `ShopLabels`, `PlaceRole`, `DataMigration`) written with [Jest-Lua](https://github.com/jsdotlua/jest-lua). Jest-Lua only runs inside Roblox, so the specs live in a separate test place:

```sh
rojo build test.project.json -o beacon-yard-tests.rbxlx
```

Open `beacon-yard-tests.rbxlx` in Studio, stay in Edit mode, and run the contents of `unit/run.server.luau` from the command bar (or with Studio MCP `execute_luau` on the Edit datamodel). Pressing Play does not work: Jest-Lua loads each spec with `debug.loadmodule` or by reading its `Source`, and a script in a Play session may do neither (`lacking capability PluginOrOpenCloud`), so all six suites fail to run. The runner runs every `*.spec` module in `unit/specs/` and prints `UNIT SUITE DONE: <n> tests passed`, or `UNIT SUITE FAILED` with the failing names above it. The test place maps `src/server` into `ServerStorage`, where scripts do not run, so no game boots in it. The Jest packages are `dev-dependencies` in `wally.toml`, so `wally install` fetches them into `DevPackages/`, and only `test.project.json` maps that folder. They never ship in the game.

From `m15` the specs also run outside Roblox, in about a second: `lune run scripts/lune/specs` loads them with a small Jest shim and a pretend DataModel that maps the same folders as `test.project.json`, and CI runs it on every push. A spec whose module needs the engine fails there, so keep logic in pure modules. The `luau-execution` CI job runs the real Jest-Lua on a Roblox server: it publishes the test place to a separate test experience and runs `tasks/run-specs.luau` in an Open Cloud Luau execution task, which has the `PluginOrOpenCloud` capability a Play session lacks. It skips until the `TEST_ROBLOX_API_KEY`, `TEST_UNIVERSE_ID` and `TEST_PLACE_ID` secrets exist.

## Start a challenge

Start from `m14-ship` unless the [challenge table](challenges/README.md) names a different tag. Create a branch or worktree for your changes.

```sh
git worktree add -b challenge/my-challenge ../yard-challenge m14-ship
cd ../yard-challenge
wally install
rojo build -o beacon-yard.rbxlx
rojo serve
```

Open the built place in Studio and connect the Rojo plugin. Make the change, press Play, and run the command from the lesson in the server command bar.

```lua
game.ServerScriptService.RunGameTests:Invoke("<test>", "<challenge id>")
```

The Course Runner prints `TEST PASS` or `TEST FAIL` for each check. When all checks pass, copy the `BY-XXXX-XXXX` value from the `PASS CODE:` line into the challenge on the course site. For a client check, use the [client command](challenges/README.md#get-a-pass-code-in-studio) in Studio's client command bar. Earlier tags use the test instructions in the lesson or its solution.

## Use your own ids

Anything tied to a Roblox account has a number: your experience, the Coin Pack developer product, the Speed Pass, the badges, the wrench animation, uploaded meshes and textures. All of them live in [src/shared/Ids.luau](src/shared/Ids.luau), and all of them are 0 in this repo. At 0 the feature switches off and the server or client prints one warning that starts with `[Ids]`:

- The Coin Pack button says to set `COIN_PACK_PRODUCT_ID`, and the server refuses the prompt.
- The Speed Pass button says to set `SPEED_PASS_ID`, and nobody gets the pass bonus.
- `BADGE_FIRST_DRILL` and `BADGE_DRONE_DOWN` are never awarded.
- The wrench swings without an animation, and the swing spark plays on a short timer instead of the animation's Impact marker.
- Walls, floor and the walkway keep their plain Roblox materials.
- The coin, drone, wrench and beacon use simple stand-in parts. From `m13` the stand-in drone is still a rig, so its rotors spin.

To use your own:

1. Copy `src/shared/Ids.local.example.luau` to `src/shared/Ids.local.luau`. Git ignores that file.
2. Replace the zeros you have IDs for. Keep one `KEY = number` entry per line so the asset and deployment scripts can read the file. Omitted keys keep their default of 0.
3. For meshes and textures (from `m06`), run `node scripts/gen-assets.mjs`. It fills the templates in `assets/templates/` with your ids and writes the models to `assets/roblox/` and the material variants to `assets/materials/`. Both folders are git-ignored. Rebuild the place file so Studio picks them up.

From `m13` the textures are four CC0 sets from ambientCG, committed in `assets/textures/` with their sources in [CREDITS.md](assets/textures/CREDITS.md): metal plate, concrete, painted metal and rust. Import those images, put their ids under the `METAL_PLATE_`, `CONCRETE_`, `PAINTED_METAL_` and `RUST_` keys, and run `gen-assets` again. The texture keys from earlier milestones (`STEEL_`, `ASPHALT_`, `PLATE_`, `COIN_GOLD_`, `STEEL_PLATE_`) are gone, so the server warns about them with `[Ids]` until you remove them from `Ids.local.luau`. `gen-assets` deletes the variants it no longer has a template for.

Meshes do not arrive through live sync. Rojo cannot set `MeshPart.MeshId`: the property is not writable from a script or a plugin, because Roblox has to rebuild the collision geometry with it. `rojo serve` creates the MeshPart, but it stays empty. To see your meshes, use one of these:

- Run `rojo build -o beacon-yard.rbxlx` and open that place file. The mesh ids are written into the file, so Studio loads them.
- In Studio, call `MeshPart:ApplyMesh(source)` from the command bar, where `source` is a MeshPart that already has the mesh (for example one you imported). It copies the mesh, its texture and its collision geometry onto the synced part.

Textures and MaterialVariants are ordinary properties, so live sync updates them.

`node scripts/check-ids.mjs` fails if a 9-digit number or an asset URL appears outside the Ids files, so a real id cannot slip into a commit. CI runs it on every push.

## Two places

From `m11` the experience has two places, and both run this same code. `PlaceRole` reads `game.PlaceId` and boots the right half:

| Place | Role | What runs |
|---|---|---|
| Start place (`PLACE_ID`) | Lobby | A small lobby built in code, the match queue and the best-drills board |
| Second place (`YARD_PLACE_ID`) | Match | The yard, and a match that starts itself when the group has arrived |
| Anything else, or an id at 0 | Solo | The game as it was up to `m10`: one place, no queue, no teleports |

Solo is what you get from a fresh clone, so everything works without a second place. To use the lobby and the match you create the second place yourself:

1. Build the place file and open it: `rojo build -o beacon-yard.rbxlx`.
2. In Studio, `File` > `Publish to Roblox` to publish it as your experience's start place. That is the lobby.
3. With the same file still open, `File` > `Publish As`, click your experience's tile, choose `Add as a new place`, and click `Create`. That is the yard.
4. Copy both place ids from the places' pages on the Creator Hub. Put them in `src/shared/Ids.local.luau`: the start place as `PLACE_ID`, the new one as `YARD_PLACE_ID`.
5. Rebuild the place file and publish it again to **both** places (steps 2 and 3, choosing the existing place each time). The code is the same in both. Only the ids in the built file tell each one what it is.
6. Join the lobby with two accounts or two test clients, step on the gold pad, and wait. With fewer players than `MATCH_SIZE` the match starts after `MATCH_WAIT_SECONDS`.

How a match gets made:

1. Stepping on the pad adds you to a `MemoryStoreQueue`. The queue's name is global to the experience, so every lobby server shares one line.
2. Each lobby server asks the queue for a group on a timer. The server that gets one publishes a message with `MessagingService` that carries a new GUID and the player ids.
3. Every lobby server receives the message and teleports its own players, with `TeleportService:TeleportAsync` and `TeleportOptions.ReservedServerId` set to that GUID. The first teleport creates the reserved server and the rest join it.
4. The match server waits for the group, runs one round, saves each player's coin haul to an `OrderedDataStore`, and teleports everyone back to the lobby, where the board shows the best hauls.

Your profile crosses the teleport through ProfileStore's session lock: the lobby server ends its session as you leave, and the yard server's session waits for it. Teleport access is fine at its defaults, because both places are in one experience and the teleports are started by the server.

MemoryStore, MessagingService and the leaderboard only work in a published place (or in Studio with access to API services turned on). Elsewhere each prints one warning and the lobby shows that scores are not available.

## Deploying

You can publish from Studio (`File` > `Publish to Roblox`). From `m14` you can also publish from the command line, or from GitHub, with Open Cloud.

**Publish a build yourself.** Create the places in Studio first and set `PLACE_ID` and `YARD_PLACE_ID` in `src/shared/Ids.local.luau`. On the Creator Dashboard, create an API key with Assets Read and Write access to your experience. Set `ROBLOX_API_KEY` in your shell before publishing. See the [Roblox place publishing guide](https://create.roblox.com/docs/cloud/guides/usage-place-publishing).

```sh
wally install
node scripts/gen-assets.mjs
rojo build -o beacon-yard.rbxlx
node scripts/publish-place.mjs both beacon-yard.rbxlx --dry-run
```

`both` targets the lobby and the yard with the same place file. Use `lobby` or `yard` to target one place. The dry run prints the requests without a key or a network call. Remove `--dry-run` to publish and wait for Roblox to report the result. The script exits with a non-zero code if the upload is rejected, the operation reports an error, or the finished version is saved but not published (`isPublished` is not `true`), so a deploy job fails instead of leaving players on the old version. Roblox requires publishing from Studio when changing certain instance types, including `SurfaceAppearance` on generated art.

**Publish from GitHub.** `.github/workflows/deploy.yml` does the same on request. It runs from the Actions tab or when you publish a GitHub Release. A manual run offers `both`, `lobby` and `yard`. A release targets both places.

1. In the repository's `Settings` > `Environments`, create an environment named `production`. Add yourself as a required reviewer, so every deploy waits for your approval.
2. In that environment, add `ROBLOX_API_KEY` and `IDS_LOCAL_LUAU` as secrets. Use the full contents of `src/shared/Ids.local.luau` for `IDS_LOCAL_LUAU`. The workflow installs the packages, writes the IDs file, generates the art, checks the code, builds the place and publishes it.

Secrets in an environment are readable only by a job that runs in it, so a pull request from a fork cannot get them, and the key never appears in a log. Scope the key to one experience. GitHub's runners have no fixed address, so leave the key's IP restriction off and set an expiry you will remember to renew.

**Switch an event on without publishing.** Experience Configs are values the running game reads (`FlagService` reads `scrap_rush` and `scrap_rush_multiplier`). Change them on the Creator Hub's `Configs` page, or with a script:

```sh
export ROBLOX_API_KEY=<a key with the universe:write scope>
node scripts/set-config.mjs scrap_rush=true scrap_rush_multiplier=2 --universe <experience id>
```

Servers pick the change up in about a minute. `.github/workflows/event.yml` runs the same script from the Actions tab, with `ROBLOX_API_KEY` and `ROBLOX_UNIVERSE_ID` as secrets in the `production` environment, so someone who is not a developer can start the weekend event with a checkbox.

## Checks

CI runs the same four commands you can run locally, after `wally install`:

```sh
stylua --check .
selene src tests
node scripts/check-ids.mjs
rojo build -o beacon-yard.rbxlx
```

`bash scripts/check-milestones.sh` runs all four on every milestone tag, each in a temporary worktree.

Pin every third-party action in `.github/workflows/` to a full commit SHA with the tag in a comment (`uses: owner/action@<40-char sha> # v4`); `node scripts/check-actions-pinned.mjs` fails CI on any other `uses:`.

From `m14`, CI also type-checks `src/` and `tests/` with `luau-lsp`: run `bash scripts/typecheck.sh` after `wally install`. The older tags are not held to it, because they were written before it existed.

From `m15` there are Lune commands (Lune is pinned in `rokit.toml`):

```sh
lune run scripts/lune/specs          # the Jest specs, outside Roblox
lune run scripts/check-data         # src/shared/data/*.json against ContentRules and ContentSchema, and GeneratedTypes.luau up to date
lune run scripts/check-data --write  # rewrite GeneratedTypes.luau after a data or schema change
lune run scripts/lune/upload-assets -- --creator user:<id> [--dry-run]   # upload texture maps, write the git-ignored id manifest
lune run scripts/lune/economy-report # m16: 30 days of the economy per player type, against its bands
lune run scripts/lune/balance-report # m16: time to kill by wrench tier, and the wave table
lune run scripts/lune/launch-dashboard -- --sample   # m17: the launch summary and alerts (--universe <id> reads the live feed)
lune run scripts/lune/incident-drill  # m17: walk the incident runbook for a mispriced Shield
lune run scripts/lune/check-challenge-modules  # pro challenge tests against the game's own modules
lune run scripts/lune/smoke          # contract checks and a 200 join and leave soak (tasks/smoke.luau)
```

The live season and kill switches are Experience Configs (see `src/shared/LiveFlags.luau` and `design/incident-runbook.md`); change them with `node scripts/set-config.mjs key=value`.

`node scripts/check-requires.mjs` (m16) fails on a require cycle between game modules.

The Yard Zone plugin builds with `rojo build plugin.project.json -o YardZone.rbxmx`; put the file in Studio's Plugins folder.

## Licence

The code is under the [MIT licence](LICENSE). The project's original art and written content are under [CC BY 4.0](LICENSE-ART.md). The art licence excludes the [ambientCG textures](assets/textures/CREDITS.md), which remain under CC0 1.0, and built-in Roblox assets such as Studio sounds, fonts and particle textures, which belong to Roblox.
