# Playtests

These tests run inside a real Play session in Roblox Studio. Nothing is mocked: they move your character, call the same server functions the game calls, and read what the game actually publishes. Rojo maps this folder to `ReplicatedStorage.GameTests`. `init.luau` returns a function and does nothing until you call it.

Each check prints `TEST PASS <name>` or `TEST FAIL <name>: <reason>`. The suite ends with `TEST SUITE DONE`.

## Run the server suite

1. Press Play (or `start_stop_play` with `is_start: true` from Studio MCP).
2. Wait until your character has spawned.
3. Switch the command bar to the server and run:

```lua
game.ServerScriptService.RunGameTests:Invoke()
```

4. Read the Output window (or `get_console_output`).
5. Stop Play.

Why a bindable: the command bar has its own `require` cache. A test that required `CoinService` from the command bar would get a second copy of every service, with no players in it. The server script requires this suite and creates `ServerScriptService.RunGameTests`, so invoking the bindable runs the suite inside the server script's cache.

## Test-only attributes

The suite sets these on `workspace` for the length of one run. The game never sets them, and `Config.luau` keeps the real numbers.

| Attribute | Effect |
|---|---|
| `TestCoinRespawnSeconds` | Delay before the next coin spawns. The real value is `Config.COIN_RESPAWN_SECONDS` (4). |

## Run the client half

In the same Play session, after the server suite, switch the command bar to the client and run:

```lua
require(game.ReplicatedStorage.GameTests.client)()
```

It checks what your screen shows and ends with `TEST CLIENT DONE`.
