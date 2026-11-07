# UI level 3: a settings menu that survives rejoin

Starts from `m06-drone-wrench`.

The check is `challenges/ui.luau`. It is not part of the default suite.

Add the runner at the bottom of `src/server/init.server.luau`, Play, then invoke `ServerScriptService.RunUiChallenge` from the server command. Delete the runner when the check passes. A command-bar `require` of `DataService` sees an empty profile.

```lua
local uiChallenge = require(ReplicatedStorage:WaitForChild("GameTests"):WaitForChild("challenges"):WaitForChild("ui"))
local uiRunner = Instance.new("BindableFunction")
uiRunner.Name = "RunUiChallenge"
uiRunner.Parent = ServerScriptService
function uiRunner.OnInvoke()
	uiChallenge.run(nil)
	return "ran"
end
```

## What the test calls

`DataService.setMusicMuted(player, muted)` stores a boolean `musicMuted` on the profile, sets the player attribute `MusicMuted` to that boolean, and leaves the save to `DataService.save`.

`saveUser` must write `musicMuted` through the existing `UpdateAsync`. `claim` must copy a boolean `musicMuted` back out, and it must write the field again so a later claim does not drop it. Missing or non-boolean values load as `false`.

Build `BeaconSettings` in a LocalScript under PlayerGui. A checkbox reads and writes the attribute, and the click fires a remote the server turns into `setMusicMuted` plus `save`. The server test does not click the checkbox. It checks the attribute and the stored row.

## Edits

On the profile types in `DataService.luau`, add `musicMuted: boolean?` wherever the table is built. In `claim`, after the speed flag is copied:

```lua
local musicMuted = false
if typeof(record.musicMuted) == "boolean" then
	musicMuted = record.musicMuted
end
```

Include `musicMuted = musicMuted` on the profile you keep and on the table you return from the transform.

In `saveUser`, copy `musicMuted = if profile.musicMuted == true then true else false` into the snapshot and into the table returned from `UpdateAsync`. Do the same in the `BindToClose` copy, or a shutdown save will omit the field and the next `claim` will store `false`.

```lua
function DataService.setMusicMuted(player: Player, muted: boolean)
	local profile = profiles[player]
	if profile == nil then
		return
	end
	profile.musicMuted = muted
	player:SetAttribute("MusicMuted", muted)
end
```

`profiles` is the existing map. If your module keeps it local, this function belongs in the same file.

The client screen is a `ScreenGui` named `BeaconSettings`, `DisplayOrder` 15, `ResetOnSpawn` false, parented to `PlayerGui`. One `TextButton` shows "Sound on" or "Sound off" from the attribute. `Activated` fires a remote such as `ShopBuy` only if you add a server branch. Cleaner: add the call beside the shop handler, or a new remote if `Remotes.luau` already lists the place you are allowed to extend. The acceptance the test enforces is the saved boolean, not the remote name.
