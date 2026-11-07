# Modules, level 3

Starts from `m06-drone-wrench`.

`Remotes.init` already creates the five events. Publish how many names that list has, on the folder the server actually parents. The attribute is an instance value, so a command-bar VM can read it even though it cannot see the server script's module table.

At the end of `Remotes.init` in `src/server/Remotes.luau`, after the loop that parents each event:

```lua
folder:SetAttribute("RemoteCount", #REMOTE_NAMES)
```

Do not type the number 5. A later chapter that adds Ping should change the attribute because the list changed.

During Play:

```lua
require(game.ReplicatedStorage.GameTests.challenges["luau-modules"]).run()
```

Output should contain `TEST PASS luau_modules_remote_count`.
