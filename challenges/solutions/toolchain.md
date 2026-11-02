# Toolchain, level 3

Starts from `m03-coins-count`.

Show this only after you have tried a Wally install yourself.

## Package

In `wally.toml`, under `[dependencies]`:

```toml
Promise = "evaera/promise@4.0.0"
```

The package realm on Wally is shared. Version 4.0.0 is the version in that package's own `wally.toml`. Run `wally install`. That creates `wally.lock` and a `Packages` folder. This repo had neither before the challenge.

In `default.project.json`, under `ReplicatedStorage`, add a sibling of `Shared`:

```json
"Packages": {
  "$path": "Packages"
}
```

Reconnect Rojo. `ReplicatedStorage.Packages.Promise` should be a ModuleScript.

## Use it

`src/shared/WallyProbe.luau`

```lua
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Promise = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Promise"))

local WallyProbe = {}

function WallyProbe.tag(): string
	if type(Promise.new) == "function" and type(Promise.resolve) == "function" then
		return "promise"
	end
	return "missing"
end

return WallyProbe
```

## Check

Start Play. Server datamodel:

```lua
local tests = game:GetService("ReplicatedStorage"):WaitForChild("GameTests")
local challenge = require(tests.challenges:WaitForChild("toolchain"))
challenge.run(nil)
```

You want `TEST PASS wally_promise_present`, `TEST PASS wally_probe_present`, and `TEST PASS wally_probe_tag`.

Remove the dependency, the project path, and `WallyProbe.luau` if this was only practice. Do not publish the place to do it.
