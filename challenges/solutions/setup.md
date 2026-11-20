# Setup, Level 3

Starts from `m03-coins-count`, the first tag whose project file maps `challenges/` into the place. Any later tag, including `main`, works too.

This proves the whole chain: a file you save on disk travels through Rojo into Studio, and Studio runs it.

1. In your clone, create `src/shared/SetupCheck.luau`:

```lua
--!strict

return {
	synced = true,
	tools = { "rojo", "stylua", "selene", "wally", "luau-lsp" },
}
```

2. Run `stylua src/shared/SetupCheck.luau` and `selene src`. Both should be quiet.
3. With `rojo serve` running and the Rojo plugin connected, look in Explorer: `ReplicatedStorage.Shared.SetupCheck` appears without restarting anything.
4. Press Play and run from the server command bar (which also prints your `BY-` pass code):

```lua
game.ServerScriptService.RunGameTests:Invoke("setup")
```

Passing lines: `TEST PASS setup_synced` and `TEST PASS setup_tools`.

If `setup_synced` says the module is missing, the file did not arrive: check that the Rojo plugin says Connected and that the file is under `src/shared`, which the project file maps to `ReplicatedStorage.Shared`.

Delete `SetupCheck.luau` when you are done. It is a probe, not part of the game.
