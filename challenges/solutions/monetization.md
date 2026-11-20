# Monetization level 3: a second product, no Creator Hub product

Starts from `m06-drone-wrench`.

The check is `challenges/monetization.luau`. It is not part of the default suite. Do not create a developer product. The test sets the `TestSecondProductId` attribute on `workspace` to `424242` and calls `MonetizationService.process` twice with that `ProductId`.

Run it from the server script cache:

```lua
local moneyChallenge = require(ReplicatedStorage:WaitForChild("GameTests"):WaitForChild("challenges"):WaitForChild("monetization"))
local moneyRunner = Instance.new("BindableFunction")
moneyRunner.Name = "RunMonetizationChallenge"
moneyRunner.Parent = ServerScriptService
function moneyRunner.OnInvoke()
	moneyChallenge.run(nil)
	return "ran"
end
```

## Contract

Both calls return `PurchaseGranted`. Leaderstats rise by 20 on the first call and do not rise on the second. The row at `r_<purchaseId>` in `BeaconYard_v1` is a table with `granted = true`, `coins = 20`, and `productId = 424242`.

Your Coin Pack (`Ids.COIN_PACK_PRODUCT_ID`) still grants 50. `424242` is only honored while the attribute is that number. Clear the attribute when you are done. The test clears it.

## Where to branch

In `MonetizationService.process`, after `readReceipt`, treat the receipt as a known product when either of these is true:

- `ProductId` equals `Ids.COIN_PACK_PRODUCT_ID` and that id is greater than 0
- `ProductId` equals `workspace:GetAttribute("TestSecondProductId")` and the attribute is a number

The grant is 50 for the Coin Pack and 20 for the test id. Keep the rest of the function: `alreadyGranted`, the player must be in this server, `DataService.save` before the receipt `UpdateAsync`, and `PurchaseGranted` only after both saves. Write `coins` as the amount you actually added, not a hard-coded 50, or the `r_` row fails the check.

A second call with the same `PurchaseId` hits `alreadyGranted` and returns `PurchaseGranted` without `addCoins`.
