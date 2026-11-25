# Monetization level 3: a second product, no Creator Hub product

Starts from `m14-ship`, with the receipt-in-profile change of `MonetizationService` (the purchase id is saved inside the profile).

The check is `challenges/monetization.luau`. It is not part of the default suite. Do not create a developer product. The test sets the `TestSecondProductId` attribute on `workspace` to `424242` and calls `MonetizationService.process` twice with that `ProductId`.

Run it in Studio Play from the server command bar:

```lua
game.ServerScriptService.RunGameTests:Invoke("monetization", "monetization-second-product")
```

The Course Runner requires the test inside the server script's require cache, so it sees the live services (a command-bar `require` would get a second, empty copy).

## Contract

Both calls return `PurchaseGranted`. Leaderstats rise by 20 on the first call and do not rise on the second. The player's profile holds the `PurchaseId` exactly once in `recentPurchaseIds`, and the saved copy (`DataService.readSaved`) holds it once too, with the same `coins` as the live profile. The coins and the id are in one record, so one save keeps both. There is no separate `r_<purchaseId>` row to look for: `MonetizationService` no longer writes one.

Your Coin Pack (`Ids.COIN_PACK_PRODUCT_ID`) still grants 50. `424242` is only honored while the attribute is that number. Clear the attribute when you are done. The test clears it.

## Where to branch

In `MonetizationService.process`, after `readReceipt`, treat the receipt as a known product when either of these is true:

- `ProductId` equals `Ids.COIN_PACK_PRODUCT_ID` and that id is greater than 0
- `ProductId` equals `workspace:GetAttribute("TestSecondProductId")` and the attribute is a number

The grant is 50 for the Coin Pack and 20 for the test id. Look the amount up by product id and pass it to `grantReceipt` as a parameter instead of reading `Config.COIN_PACK_COINS` there. Keep the rest of the order, because it is what makes a replay safe: the player must be in this server, `ReceiptRules.hasPurchase` returns `PurchaseGranted` for an id already in the profile, `ReceiptRules.applyReceipt` adds the coins and writes the id into the same profile, `DataService.save` waits for the save, `undoReceipt` takes the grant back if the save failed, and `PurchaseGranted` goes out only after the save landed. Pass the amount to `applyReceipt` as well as to the undo, so the profile gets the amount you actually added, not a hard-coded 50.

A second call with the same `PurchaseId` finds the id in the profile and returns `PurchaseGranted` without adding coins.
