# Beacon Yard (game repo)

The game for the Beacon Yard Roblox course. Luau in `src/`, synced into Studio by Rojo 7.5.1. Tools are pinned in `rokit.toml`. Rokit's shims only resolve inside a folder that has a `rokit.toml` above it.

## Milestones

- Milestones are annotated tags `mNN-name` on `main`, a linear patch stack. `m00`..`m05` build a hand-placed yard; `m06` moves the yard into `MapBuilder` and finishes the core loop. One new idea per milestone, a header comment in every Luau file.
- Published tags never move. Before publication the stack may be rebuilt, but every tag must still pass `bash scripts/check-milestones.sh` (stylua, selene, id guard, rojo build in a temp worktree per tag).
- `MILESTONES.md` is generated: `node scripts/milestones.mjs` after adding a tag.
- Challenges live in `challenges/` (mapped to `ReplicatedStorage.GameTests.challenges`). A challenge file first appears at the tag it starts from, and carries `milestone = "<tag>"` plus a header line.

## Ids (account-bound numbers)

- Every account id lives in `src/shared/Ids.luau` with default 0. A user's own ids go in the git-ignored `src/shared/Ids.local.luau` (Rojo names it `Ids.local`; `*.example.luau` is glob-ignored). `Ids.asset(id)` builds the content string and returns nil for 0.
- At 0 a feature switches off with one warning prefixed `[Ids]`: Coin Pack button and prompt, wrench animation, MaterialVariants (plain materials), mesh models (MeshForge or plain stand-ins). The test suite allows `[Ids]` warnings.
- `node scripts/check-ids.mjs` fails on any 9+ digit number or asset URL outside the Ids files. Do not write the asset URL prefix in docs or code outside `Ids.luau`; scripts build it from two string pieces.
- Uploaded meshes and textures are not in the repo. `node scripts/gen-assets.mjs` fills `assets/templates/*.rbxmx` (`{{KEY}}` placeholders) into `assets/roblox/` (mapped to `ReplicatedStorage.Assets`) and writes MaterialVariants into `assets/materials/` (mapped to `MaterialService`). Both outputs are git-ignored. A model is written only when all its mesh ids are set.

## Engine gotchas

- Rojo turns `src/server` into one Script whose siblings are child ModuleScripts. `init.server.luau` requires them with `require(script.X)`; sibling modules use `script.Parent.X`.
- The Studio command bar has its own `require` cache. Requiring services from it gives empty copies. Run the suite with `game.ServerScriptService.RunGameTests:Invoke()` (server), then `require(game.ReplicatedStorage.GameTests.client)()` (client).
- `PivotTo` on an anchored part does not fire `Touched`. The drone hurts players by a server distance check, not a touch.
- A running server script cannot set `MaterialVariant.BaseMaterial`, so variants must be in the place file. Scripts also cannot set `MeshPart.MeshId` at runtime, so meshes come from the generated rbxmx models.
- Rojo live sync cannot set `MeshPart.MeshId` either (write security is `NotAccessibleSecurity`). `rojo serve` leaves synced MeshParts empty. Meshes appear only after `rojo build` plus opening that place file, or by `MeshPart:ApplyMesh(source)` in Studio.
- Rojo 7.5.1 rejects binary `.rbxm` with `MeshPart.Tags`. Keep models as `.rbxmx`.
- A CFrame in `default.project.json` needs the explicit form `{ "CFrame": { "position": [...], "orientation": [[row0], [row1], [row2]] } }`.
- From `m06`, `Workspace.Yard` exists only during Play (`MapBuilder`). Up to `m05` it is in the project file.
- DataStores and `AnalyticsService` throw in an unpublished place. Both warn once and the session continues; the DataStore checks then print `TEST SKIP`.
- A Studio session opened before `TextChatService.ChatVersion` was set cannot switch it from a script. Reopen the built place so `RBXGeneral` exists.
- When a character spawns, Studio logs `Asset type does not match` for one of its own sounds. Not the game's request; the suite allows it.

## Scrub rules

No personal names, Roblox usernames, machine paths, machine details or real account ids anywhere in the repo or its history. Commit as the neutral repo identity, never a personal one.
