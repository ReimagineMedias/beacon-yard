# Playtests

These tests run inside a real Play session in Roblox Studio. Nothing is mocked: they move your character, call the same server functions the remotes call, and read what the game actually publishes. Rojo maps this folder to `ReplicatedStorage.GameTests`. `init.luau` returns a function and does nothing until you call it.

Each check prints `TEST PASS <name>` or `TEST FAIL <name>: <reason>`. The suite ends with `TEST SUITE DONE`.

## Milestones m00 to m02

The smoke test only reads the place, so it can run from the command bar. Press Play, then in the command bar:

```lua
require(game.ReplicatedStorage.GameTests)()
```
