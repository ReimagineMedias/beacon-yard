# Remotes, level 3

Starts from `m06-drone-wrench`.

Add one RemoteEvent, created by the server, with a reply the server chooses. The client may send anything. The reply is still `pong`.

In `src/server/Remotes.luau`, add the name:

```lua
local REMOTE_NAMES: { string } = { "RoundState", "Feedback", "ShopOpen", "ShopBuy", "Swing", "Ping" }
```

In `src/server/init.server.luau`, immediately after `Remotes.init()`:

```lua
Remotes.get("Ping").OnServerEvent:Connect(function(player: Player, _payload: unknown)
	Remotes.get("Ping"):FireClient(player, "pong")
end)
```

Do not create Ping from a LocalScript. Do not `FireClient` the client's argument back. `_payload` is ignored on purpose.

`Remotes.fireClient` types its extra arguments as string, number, boolean, Vector3, or nil. `FireClient` on the instance accepts the string `pong` directly, which is what the snippet uses.

During Play, switch to the client command bar:

```lua
require(game.ReplicatedStorage.GameTests.challenges.remotes).run()
```

The server command bar cannot `FireServer`. Output should contain `TEST PASS remotes_ping`.

If you also set `RemoteCount` from `#REMOTE_NAMES`, the attribute becomes 6 after this change. The modules test accepts that, as long as the original five events are still in the folder.
