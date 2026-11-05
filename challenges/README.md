# Challenges

Each challenge is a small change to the game, a test that fails until you make it, and a written solution in `solutions/`. Try the change before you read the solution. Challenges are not part of the default suite: `RunGameTests` never runs them.

Every challenge starts from a milestone tag. Check that tag out (or any later one) before you begin. The module's header and its `milestone` field name the tag too.

| Challenge | Starts from | What you change |
|---|---|---|
| `platform` | `m03-coins-count` | Camera zoom limits on StarterPlayer in the project file |
| `data-model` | `m03-coins-count` | A `ReplicatedStorage.Config` folder in the project file |
| `rojo-and-git` | `m03-coins-count` | A new server module that Rojo syncs live |
| `toolchain` | `m03-coins-count` | A Wally package and a module that uses it |
| `playtesting` | `m03-coins-count` | A server-only attribute set at boot |
| `debugging` | `m04-two-sides` | Fix the 12-stud payout rule in a learner file with a breakpoint |
| `ai-assisted-dev` | `m05-the-round` | A shared module, written with an AI assistant, that returns the Idle HUD label |

## How a challenge module works

Rojo maps this folder to `ReplicatedStorage.GameTests.challenges`, so `challenges/<name>.luau` becomes `GameTests.challenges.<name>`. The module returns a table:

```lua
{
	name = "playtesting",
	milestone = "m03-coins-count",
	run = function(ctx)
		-- prints TEST PASS <name> or TEST FAIL <name>: <reason>
	end,
}
```

`ctx` may be nil. Files under `work/` are learner files that a challenge test reads. You edit those, not the test.

## Run a challenge that only reads the place

Most early challenges read instances and properties and do not need the server services. Press Play, switch the command bar to the server, and run:

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges.playtesting)
challenge.run(nil)
```

A file name with a hyphen is not a legal dot name. Use brackets:

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges["data-model"])
challenge.run(nil)
```

## Run a challenge that needs the live services

The command bar has its own `require` cache (see `tests/README.md`). A challenge that requires `ServerScriptService.Server` modules such as `DataService` would get a second, empty copy from there. Do what the suite does: add a bindable next to `RunGameTests` in `src/server/init.server.luau`, press Play, and invoke it. Remove the bindable when the check passes. The shape is:

```lua
local challenge = require(ReplicatedStorage:WaitForChild("GameTests"):WaitForChild("challenges"):WaitForChild("ui"))
local runner = Instance.new("BindableFunction")
runner.Name = "RunUiChallenge"
runner.Parent = ServerScriptService
function runner.OnInvoke()
	challenge.run(nil)
	return "ran"
end
```

Then, from the server command bar:

```lua
game.ServerScriptService.RunUiChallenge:Invoke()
```

Do not point `RunGameTests` at a challenge. That bindable stays the full suite.
