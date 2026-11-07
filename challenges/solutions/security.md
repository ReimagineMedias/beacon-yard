# Security, level 3

Starts from `m06-drone-wrench`.

Rate-limit every ShopBuy on the server. The pattern is the wrench gap. The deny text is `Too fast`. The window is 0.5 seconds. Record the time before the item branches, including a buy that will fail because the player is poor. A rejected call still counts, so a burst cannot slide the window by failing.

In `src/server/ShopService.luau`:

```lua
local Players = game:GetService("Players")

local BUY_GAP = 0.5
local lastBuy: { [Player]: number } = {}

Players.PlayerRemoving:Connect(function(player: Player)
	lastBuy[player] = nil
end)
```

At the top of `ShopService.purchase`, before `if item == "Speed"`:

```lua
function ShopService.purchase(player: Player, item: unknown)
	local now = workspace:GetServerTimeNow()
	local previous = lastBuy[player]
	if previous ~= nil and now - previous < BUY_GAP then
		feedback(player, "deny", "Too fast")
		return
	end
	lastBuy[player] = now

	if item == "Speed" then
		buySpeed(player)
		return
	end
	-- Shield and CoinPack stay as they are.
end
```

Do not read a timestamp from the client. Two fires in the same server timestamp have a difference of 0, which is inside 0.5, so the second is rejected.

During Play, switch to the client command bar. Step off a coin pad if you can, so a pickup does not confuse the coin delta. Then:

```lua
require(game.ReplicatedStorage.GameTests.challenges.security).run()
```

The test fires `ShopBuy` with `Speed` twice and listens to Feedback. Output should contain `TEST PASS security_shop_rate`.

A require of ShopService from the server command bar is a different module cache. Its `lastBuy` table is not the one the remote calls. That is why the test fires from the client.

## The suite's shop_shield

The gap breaks `shop_shield` in `tests/init.luau`. The suite buys Speed and then Shield in the same moment. The second call is inside 0.5 seconds, so `purchase` returns `Too fast`. Coins stay at the post-speed total and `ShieldCharges` stays nil.

The old test was written when two buys could share one instant. A rate limit makes that instant a rejected second request. You update the test to wait out the window you added. You still expect the shield to be bought.

After the `shop_speed` expect, and before `local beforeShield`, add:

```lua
	task.wait(0.6)
```

The next lines stay:

```lua
	local beforeShield = coinValue(player)
	ShopService.purchase(player, "Shield")
```

0.6 seconds is longer than `BUY_GAP`. The shield purchase is allowed, coins drop by `SHIELD_PRICE`, and charges become 1.

Stock has no gap, so the same wait still buys the shield. The suite stays green without the rate limit and with it. Deleting `shop_shield`, or waiting only on the challenge module, would hide the break instead of describing the new rule.
