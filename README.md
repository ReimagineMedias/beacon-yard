# Beacon Yard

Beacon Yard is the game you build in the Beacon Yard Roblox course. It is a walled yard at dusk. You touch pads to collect coins, start a drill at the beacon, fight a drone with a wrench, and spend coins at the quartermaster. The code is Luau, kept in plain files and synced into Roblox Studio with Rojo.

The repo is a stack of milestones. Each milestone is a git tag that adds one idea to the tag before it, starting from an empty baseplate.

## What you need

- Roblox Studio.
- [Rokit](https://github.com/rojo-rbx/rokit). It installs the exact versions of Rojo, StyLua, Selene and Wally that `rokit.toml` pins.
- The Rojo plugin for Studio. `rojo plugin install` installs the version that matches the CLI.
- Git.
- Node.js 18 or newer, only for the scripts in `scripts/`.

## Run it

```sh
git clone <this repo> beacon-yard
cd beacon-yard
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

From `m09` the game uses Wally packages. [React-lua](https://github.com/jsdotlua/react-lua) (`jsdotlua/react` and `jsdotlua/react-roblox`, version 17.2.1) draws the shop. From `m10`, [ProfileStore](https://github.com/MadStudioRoblox/ProfileStore) (`lm-loleris/profilestore`) does the saving. `wally.toml` names them and `wally.lock` pins the exact versions. `wally install` downloads server packages into `ServerPackages/` (mapped into `ServerScriptService`) and shared packages into `Packages/` (mapped into `ReplicatedStorage`). Run `wally install` again after you check out a different tag or change `wally.toml`. Without the folders, `rojo build` stops with an error about `Packages` or `ServerPackages`.

`ServerPackages/` and `Packages/` are git-ignored, and `wally.lock` is committed. That is the usual layout for Rojo and Wally projects: the lockfile makes every install the same, and the downloaded code stays out of your history. Sleitnick's Knit and RbxUtil and jsdotlua's react-lua ignore their package folders the same way.

## Milestones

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

Later milestones (`m14` to `m14`) build on `m13`. [MILESTONES.md](MILESTONES.md) has a summary and the diff stats for every tag.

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

Open `beacon-yard-tests.rbxlx` in Studio and press Play. The `RunUnitTests` script runs every `*.spec` module in `unit/specs/` and prints `UNIT SUITE DONE: <n> tests passed`, or `UNIT SUITE FAILED` with the failing names above it. The test place maps `src/server` into `ServerStorage`, where scripts do not run, so no game boots in it. The Jest packages are `dev-dependencies` in `wally.toml`, so `wally install` fetches them into `DevPackages/`, and only `test.project.json` maps that folder. They never ship in the game.

CI builds the test place and type-checks the specs, but does not run them, because running Roblox code needs Roblox. Running them from CI would need Open Cloud's Luau execution, which this repo does not use yet.

## Challenges

[challenges/](challenges/README.md) holds practice challenges with a test and a written solution each. Every challenge names the milestone it starts from.

## Use your own ids

Anything tied to a Roblox account has a number: your experience, the Coin Pack developer product, the wrench animation, uploaded meshes and textures. All of them live in [src/shared/Ids.luau](src/shared/Ids.luau), and all of them are 0 in this repo. At 0 the feature switches off and the server or client prints one warning that starts with `[Ids]`:

- The Coin Pack button says to set `COIN_PACK_PRODUCT_ID`, and the server refuses the prompt.
- The wrench swings without an animation, and the swing spark plays on a short timer instead of the animation's Impact marker.
- Walls, floor and the walkway keep their plain Roblox materials.
- The coin, drone, wrench and beacon use simple stand-in parts.

To use your own:

1. Copy `src/shared/Ids.local.example.luau` to `src/shared/Ids.local.luau`. Git ignores that file.
2. Replace the zeros you have ids for. Leave out the rest.
3. For meshes and textures (from `m06`), run `node scripts/gen-assets.mjs`. It fills the templates in `assets/templates/` with your ids and writes the models to `assets/roblox/` and the material variants to `assets/materials/`. Both folders are git-ignored. Rebuild the place file so Studio picks them up.

Meshes do not arrive through live sync. Rojo cannot set `MeshPart.MeshId`: the property is not writable from a script or a plugin, because Roblox has to rebuild the collision geometry with it. `rojo serve` creates the MeshPart, but it stays empty. To see your meshes, use one of these:

- Run `rojo build -o beacon-yard.rbxlx` and open that place file. The mesh ids are written into the file, so Studio loads them.
- In Studio, call `MeshPart:ApplyMesh(source)` from the command bar, where `source` is a MeshPart that already has the mesh (for example one you imported). It copies the mesh, its texture and its collision geometry onto the synced part.

Textures and MaterialVariants are ordinary properties, so live sync updates them.

`node scripts/check-ids.mjs` fails if a 9-digit number or an asset URL appears outside the Ids files, so a real id cannot slip into a commit. CI runs it on every push.

## Checks

CI runs the same four commands you can run locally, after `wally install`:

```sh
stylua --check .
selene src tests
node scripts/check-ids.mjs
rojo build -o beacon-yard.rbxlx
```

`bash scripts/check-milestones.sh` runs all four on every milestone tag, each in a temporary worktree.

From `m14`, CI also type-checks `src/` and `tests/` with `luau-lsp`: run `bash scripts/typecheck.sh` after `wally install`. The older tags are not held to it, because they were written before it existed.

## Licence

The code is under the [MIT licence](LICENSE). Art and written content (meshes, textures, images, and the prose in the docs) are under [CC BY 4.0](LICENSE-ART.md). Studio's built-in sounds, fonts and particle textures belong to Roblox and are not covered by either licence.
