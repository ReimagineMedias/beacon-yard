# Data model, Level 3

Starts from `m03-coins-count`.

`default.project.json` is the map. A name is not unique by itself. `ReplicatedStorage.Shared.Config` is already the ModuleScript of numbers. This challenge adds a different instance at `ReplicatedStorage.Config`, a Folder, declared in the project file. It is not a `$path`, and no script creates it. After Rojo syncs, the folder is in the edit model. Stop does not remove it.

In `default.project.json`, add `Config` inside `ReplicatedStorage`, as a sibling of `Shared` and `GameTests`. Leave the other entries as they are:

```json
"Config": {
  "$className": "Folder"
}
```

Leave `src/shared/Config.luau` where it is. Do not move that module up to ReplicatedStorage, and do not change its class.

Sync. The folder exists before Play. Run the module during Play anyway, from the server, so the runner matches the other chapters:

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges["data-model"])
challenge.run(nil)
```

Passing lines:

- `TEST PASS data_model_config_folder`
- `TEST PASS data_model_shared_config`

`data_model_config_folder` fails when `ReplicatedStorage.Config` is missing or is not a Folder. `data_model_shared_config` fails when the module under Shared is gone.
