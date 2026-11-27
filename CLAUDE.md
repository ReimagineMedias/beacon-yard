# Beacon Yard (game repo)

The game for the Beacon Yard Roblox course. Luau in `src/`, synced into Studio by Rojo 7.5.1. Tools are pinned in `rokit.toml`. Rokit's shims only resolve inside a folder that has a `rokit.toml` above it.
After cloning, run `git config core.hooksPath .githooks`.

## Milestones

- Milestones are annotated tags `mNN-name` on `main`, a linear patch stack. `m00`..`m05` build a hand-placed yard; `m06` moves the yard into `MapBuilder` and finishes the core loop. One new idea per milestone, a header comment in every Luau file.
- The later milestones follow course order: `m07-feel`, `m08-crawler`, `m09-react-shop`, `m10-memory`, `m11-two-places`, `m12-money`, `m13-art-pass`, `m14-ship`. The previous stack is archived under `legacy/*`.
- Published tags never move. Before publication the stack may be rebuilt, but every tag must still pass `bash scripts/check-milestones.sh` (stylua, selene, id guard, rojo build in a temp worktree per tag).
- `MILESTONES.md` is generated: `node scripts/milestones.mjs` after adding a tag.

## Start a challenge

Create a branch or worktree from `m14-ship` unless the [challenge table](challenges/README.md) lists an earlier tag. Build the place and sync it with Rojo as shown in the [setup steps](README.md#start-a-challenge). In Play at `m14-ship`, run `game.ServerScriptService.RunGameTests:Invoke("<test>", "<challenge id>")` on the server. For client tests such as `ui`, run `require(game.ReplicatedStorage.GameTests.RunChallenge)("<test>", "<challenge id>")` on the client. The Course Runner prints `TEST PASS` or `TEST FAIL` for each check and `PASS CODE: BY-XXXX-XXXX` when they all pass. Paste the code into the course site.

- Rojo maps `challenges/` to `ReplicatedStorage.GameTests.challenges`. A module's `milestone` field and header may record its original base tag. Use the challenge table for the current start tag.
- `node scripts/check-challenges.mjs` checks that every test has one row and a solution, and that every learner file is read by a test. The capstone solution guides cover several tests each.

## Ids (account-bound numbers)

- Every account id lives in `src/shared/Ids.luau` with default 0. A user's own ids go in the git-ignored `src/shared/Ids.local.luau` (Rojo names it `Ids.local`; `*.example.luau` is glob-ignored). `Ids.asset(id)` builds the content string and returns nil for 0.
- At 0 a feature switches off with one warning prefixed `[Ids]`: Coin Pack button and prompt, wrench animation, MaterialVariants (plain materials), mesh models (MeshForge or plain stand-ins). The test suite allows `[Ids]` warnings.
- `node scripts/check-ids.mjs` fails on any 9+ digit number or asset URL outside the Ids files. Do not write the asset URL prefix in docs or code outside `Ids.luau`; scripts build it from two string pieces.
- Uploaded meshes and textures are not in the repo. `node scripts/gen-assets.mjs` fills `assets/templates/*.rbxmx` (`{{KEY}}` placeholders) into `assets/roblox/` (mapped to `ReplicatedStorage.Assets`) and writes MaterialVariants into `assets/materials/` (mapped to `MaterialService`). Both outputs are git-ignored. A model is written only when all its mesh ids are set.

## The crawler (from `m08`)

- `CrawlerBrain` is pure (state table `Idle/Chase/Attack/Stunned`, `shouldRepath`, `agentParams`) so tests need no crawler. It matches the course's `challenges/npc-pathfinding.luau` contract. `CrawlerService` is the muscle: one loop per crawler, `PathfindingService:CreatePath`, `Humanoid:MoveTo` along waypoints, `Path.Blocked` plus a stuck timer force a re-path.
- The crawler is a Humanoid (R15, `RequiresNeck` false, HipHeight 0.5) on a single `HumanoidRootPart` body, tagged `Crawler`, server-owned (`SetNetworkOwner(nil)`). Only an unverified-in-Studio assumption: a leg-less R15 Humanoid stands and walks. The wrench raycast includes `Drone` and `Crawler` tags; `CombatService.targetTag` routes the damage.
- `RoundService` is untouched: `init.server` passes a `setDroneActive` that switches both enemies. `ScrapStack1/2` in `MapBuilder` are the obstacles. Test hooks: workspace `TestNoCrawler`, root attribute `TestTarget`, `CrawlerService.spawnForTest`.

## The React shop (from `m09`)

- Packages: `jsdotlua/react@17.2.1` and `jsdotlua/react-roblox@17.2.1` (community React-lua, latest on Wally 2026-11-23; Roblox also publishes `roblox/react@17.3.13`, not used). Shared realm, so `Packages/` is mapped to `ReplicatedStorage.Packages`. `ReactRoblox.act` does not exist in 17.2.1, so tests poll.
- `ShopGui.start` makes the ScreenGui (with `UiScale`) and mounts `ShopApp` through `createPortal` into it from a detached Folder root, because a React root clears its container's children on first render. React names each Instance after its nearest keyed ancestor, so every child is in a keyed table (`Panel`, `Speed`, `SpeedPass`...); an unkeyed child inherits the parent's name.
- Button text is pure (`src/shared/ShopLabels.luau`) and tested without UI. `Accessibility.onChanged` now returns a disconnect for effects.
- The pop-in tween and the B-to-close binding live in effects keyed on `open`; the out-tween from m07 was dropped.

## Saving (from `m10`)

- `DataService` wraps ProfileStore (`lm-loleris/profilestore@1.0.3`, server realm, so `[server-dependencies]` and `ServerPackages/`). `ServerPackages/` is git-ignored, `wally.lock` is committed; run `wally install` before `rojo build` (check-milestones and CI do). `m06` to `m09` keep the hand-rolled DataService for the before-and-after lesson.
- Profiles live in `Config.PROFILE_STORE_NAME` (`BeaconYard_v2`), key `Player_<UserId>`. A new store name, because ProfileStore overwrites a key that holds a non-ProfileStore value. `DataMigration` imports the old `BeaconYard_v1` record once (`legacyImported`).
- Receipts (after `m14-ship`): the purchase id is saved inside the profile (`recentPurchaseIds`, last 50, default `{}` through `Reconcile`), in the same write as the coins. `ReceiptRules` (pure, `unit/specs/ReceiptRules.spec.luau`) holds `applyReceipt`/`undoReceipt`; `MonetizationService.process` checks the id, applies, `DataService.save` waits, undoes on a failed save, returns `PurchaseGranted` only after the save. The `BeaconYard_v1` rows `r_<purchaseId>` from `m12` and `m13` (id written after the profile save, so a stop in between paid twice) are no longer written; they are read once for an id missing from the profile. Tags `m06` to `m14-ship` keep the old two-write version. Untested live: only a published place with API access runs `receipt_idempotent` and `receipt_saved_with_coins`.
- Without DataStore access ProfileStore switches to an in-memory mock and only prints. Tests use `ProfileStore.Mock` for load, lock and save; a second `StartSessionAsync` on a held key in one server errors with "already loaded".

## Two places (from `m11`)

- One experience, two places, one codebase. `PlaceRole` (shared) maps `game.PlaceId` to `Lobby` (`Ids.PLACE_ID`, the start place), `Match` (`Ids.YARD_PLACE_ID`) or `Solo` (default, ids at 0, every test run). `init.server` branches on it; Solo is the old boot order. Both published places get the same built `.rbxlx`.
- Matchmaking: `QueueService` (lobby) uses a `MemoryStoreQueue` (`ReadAsync` hides items until `RemoveAsync`, so every server may run the loop), `MessagingService` to broadcast `{serverId, userIds}`, and `TeleportService:TeleportAsync` with `TeleportOptions.ReservedServerId` (a GUID). `ReserveServerAsync` and access codes are deprecated as of 2026-11, do not use them. `MatchRules` is the pure part (validation, group readiness).
- `MatchService` (match place) waits for `expected` players from teleport data, requests the round, records coin haul to `LeaderboardService` (`OrderedDataStore`, keep best via `UpdateAsync` returning nil), and teleports back. ProfileStore's session lock carries the profile across places.
- Not playtested in Studio: teleports, the queue and messaging need a published place with two places. `tests/` covers only the pure rules and the Solo path.

## Money and analytics (from `m12`)

- `PassService` owns the Speed Pass: `UserOwnsGamePassAsync` on join and after `PromptGamePassPurchaseFinished` (server), result in the `SpeedPass` player attribute; `DataService.applySpeed` adds `Config.PASS_SPEED_BONUS`.
- `BadgeAwards.award(player, key)` returns `off`/`already`/`queued` and never yields: one try per badge per session, `GetBadgeInfoAsync().IsEnabled`, `UserHasBadgeAsync`, then `AwardBadgeAsync` (the non-deprecated name), all in pcall on a spawned thread. Failures print `[Badges]` (not warn) so a Studio refusal does not fail `no_output_errors`.
- `Analytics`: `log` (custom), `onboarding` (LogOnboardingFunnelStepEvent; furthest step saved in the profile as `onboardingStep`), `coinSource`/`coinSink` (LogEconomyEvent with `Enum.AnalyticsEconomyFlowType` and an `Enum.AnalyticsEconomyTransactionType` name). Events only send from a published game's server.

## Art (from `m13`)

- Textures are four ambientCG CC0 sets in `assets/textures/` (MetalPlates014, Concrete030, PaintedMetal016, Metal041B; 1K JPG, Color/NormalGL/Roughness/Metalness). Sources and licence in `assets/textures/CREDITS.md`; they are the CC0 exception to LICENSE-ART. Roblox wants OpenGL normal maps. No ComfyUI/SDXL-Turbo or Studio-generated texture is used from `m13`.
- MaterialVariant templates live in `assets/templates/materials/*.rbxmx` with `{{KEY}}` placeholders; `gen-assets` fills them and deletes stale `assets/materials/*.rbxmx`. Variants: `beacon_yard_plate` (Metal, walkway), `beacon_yard_concrete` (Concrete, shop), `beacon_yard_floor` (Asphalt, floor), `beacon_yard_rust` (DiamondPlate, walls).
- The drone is a Motor6D rig (body + RotorFL/FR/BL/BR, joints `Rotor<XX>Motor`) in both the uploaded template and the MeshForge stand-in. Bones were not used because skin weights must come from a modelling tool. `RotorClient` sets `Transform` on `PreSimulation` per client; `DroneService.attachUploaded` does not weld or anchor Motor6D-driven parts.

## Shipping (from `m14`)

- `scripts/typecheck.sh` runs `luau-lsp` 1.70.1 (pinned in `rokit.toml`, globals downloaded to git-ignored `.luau-types/`) over `src tests` with the `default.project.json` sourcemap, then `unit` with the `test.project.json` sourcemap. CI has a `types` job. Only main is held to it; tags m00 to m11 fail it. Set `LUAU_LSP=` to use a binary not on PATH. Checker quirks that cost time: a `require(helper(...))` is "unsupported path" (use `require(folder:WaitForChild("X"))`); `local x = f()` can widen a literal union to string, so annotate it; a bare `{ n = 5 }` is not accepted where a `{ [string]: string | number }?` is wanted, so build it through a typed helper; OrderedDataStore `UpdateAsync` cannot return nil.
- Jest-Lua 3.10.0 is a `[dev-dependencies]` entry, so it installs to git-ignored `DevPackages/` and only `test.project.json` maps it (with `src/server` in `ServerStorage` so nothing boots). Specs are `unit/specs/*.spec.luau`; `unit/run.server.luau` runs them in Studio. Wally needs `[place] shared-packages` for dev packages that depend on shared ones. CI builds and type-checks the specs but does not run them: Jest-Lua only runs inside Roblox.
- `Workspace.StreamingEnabled` with min radius 128 and target 512. Client code finds parts by tag or `FindFirstChild` only.
- Strings: `src/locale/Strings.csv` becomes `LocalizationService.BeaconStrings` (Rojo maps CSV to LocalizationTable; columns `Key,Source,Context,Example,en,fr,es`, SourceLocaleId `en`). `ShopLabels.source()` holds the English templates and the `localization_table` test fails if the CSV drifts. `Localize.t` asks the player's Translator and falls back to English. FormatByKey throws on a missing key or argument, so it is always in pcall.
- Event flag: `FlagService` reads Experience Configs (`ConfigService:GetConfigAsync`, server only) keys `scrap_rush` and `scrap_rush_multiplier`; `CoinService` multiplies pickups. `start` returns at once: the snapshot loads in a `task.spawn` (an unpublished place waits about 30 s on `GetConfigAsync`), and until it lands every flag has its default (event off, multiplier 1; `FlagService.effectiveMultiplier`). It warns once if the load fails (the only `[Flags]` warn; `no_output_errors` does not ignore it). Each key is read once per snapshot version into a cache (the engine warns `Config value not found for key` on every read of an undefined key and the game cannot list keys), so every question reads the cache and `FlagService.refresh` re-reads it; after the first load one `print` line `[Flags] Experience Configs: N keys not set, using defaults: ...` (`FlagService.missingKeys`, `missingLine`, pure) names the unset keys. `no_output_errors` ignores that engine warning. `ConfigService:SetTestingValue` lets a test flip it for one server, then call `FlagService.refresh()` so the cache sees it.
- Open Cloud: `scripts/publish-place.mjs` (Assets API Update Asset, polls the operation, exits non-zero unless the finished version has `isPublished` true; `scripts/publish-place.test.mjs` runs it against a mocked Open Cloud, and `node --test scripts/*.test.mjs` runs all script tests because Node 24 does not take a bare directory) and `scripts/set-config.mjs` (Experience Configs draft PATCH then publish), both with `--dry-run`. Workflows `deploy.yml` and `event.yml` use environment `production` and secrets `ROBLOX_API_KEY`, `IDS_LOCAL_LUAU`, `ROBLOX_UNIVERSE_ID`. Never run them against real ids from an agent.

## Client systems (from `m07`)

- Every input binding is in `src/client/Controls.luau` (action name, keyboard key, gamepad button, touch button). Modules call `Controls.bind`, never `ContextActionService:BindAction` directly. Gamepad ButtonX is taken by ProximityPrompts, so Settings uses DPadUp.
- Accessibility options (`ReducedMotion`, `LargeText`) are Player attributes written only by `SettingsService` (remote `SetSetting`). The client registers text with `Accessibility.text(label, baseSize)`. Roblox already scales text for its own Text Size setting, so LargeText starts false; ReducedMotion is seeded from `GuiService.ReducedMotionEnabled`.
- Studio's `content/sounds` folder ships only a few files (no `.wav` at all), so `Config.SOUNDS` uses `volume_slider.ogg`, `action_*.mp3`, `impact_explosion_03.mp3` and `ouch.ogg` with per-kind pitch. Particles use `rbxasset://textures/particles/sparkles_main.dds`.
- The wrench swing spark fires on the `Impact` KeyframeMarker (`AnimationTrack:GetMarkerReachedSignal`). With `Ids.WRENCH_SWING_ANIMATION` at 0 it fires after `Config.SWING_IMPACT_FALLBACK_SECONDS`.

## Engine gotchas

- Rojo turns `src/server` into one Script whose siblings are child ModuleScripts. `init.server.luau` requires them with `require(script.X)`; sibling modules use `script.Parent.X`.
- The Studio command bar has its own `require` cache. Requiring services from it gives empty copies. Run the suite with `game.ServerScriptService.RunGameTests:Invoke()` (server), then `require(game.ReplicatedStorage.GameTests.client)()` (client).
- `PivotTo` on an anchored part does not fire `Touched`. The drone hurts players by a server distance check, not a touch.
- A running server script cannot set `MaterialVariant.BaseMaterial`, so variants must be in the place file. A variant only shows on parts whose Material equals its BaseMaterial. Scripts also cannot set `MeshPart.MeshId` at runtime, so meshes come from the generated rbxmx models.
- Rojo live sync cannot set `MeshPart.MeshId` either (write security is `NotAccessibleSecurity`). `rojo serve` leaves synced MeshParts empty. Meshes appear only after `rojo build` plus opening that place file, or by `MeshPart:ApplyMesh(source)` in Studio.
- Rojo 7.5.1 rejects binary `.rbxm` with `MeshPart.Tags`. Keep models as `.rbxmx`.
- A CFrame in `default.project.json` needs the explicit form `{ "CFrame": { "position": [...], "orientation": [[row0], [row1], [row2]] } }`.
- From `m06`, `Workspace.Yard` exists only during Play (`MapBuilder`). Up to `m05` it is in the project file.
- DataStores and `AnalyticsService` throw in an unpublished place. Both warn once and the session continues; the DataStore checks then print `TEST SKIP`.
- A Studio session opened before `TextChatService.ChatVersion` was set cannot switch it from a script. Reopen the built place so `RBXGeneral` exists.
- When a character spawns, Studio logs `Asset type does not match` for one of its own sounds. Not the game's request; the suite allows it.

## Scrub rules

No personal names, Roblox usernames, machine paths, machine details or real account ids anywhere in the repo or its history. Commit as the neutral repo identity, never a personal one.
