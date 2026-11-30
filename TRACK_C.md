# Track C: the exchange

Players can list items for coins and buy each other's listings, from any server. The scaffolding is here. The part that decides whether a coin or an item is ever duplicated or lost, `ExchangeLedger`, is a stub. Your job is to write it and prove it survives an attack.

## What exists

| File | What it does |
|---|---|
| `src/shared/ExchangeLedger.luau` | The stub you replace. Its header is the contract: `list`, `claim`, `settle`, the options and the two limits |
| `src/server/ExchangeService.luau` | The service around it: DataStores for listings and for the sellers' mailbox, the remotes `ExchangeList` and `ExchangeBuy`, the stash and the coins, the policy gate and the MessagingService nudge |
| `src/shared/ExchangeMail.luau`, `DataService.applyExchangeMail` | The seller's side: each mailbox entry pays once per listing id when the profile loads, or when the nudge arrives |
| `RemoteGuard.RULES.ExchangeList`, `.ExchangeBuy` | Rate, argument limits and the `exchange` kill switch (`exchange_enabled` in `LiveFlags`) |

Trading needs `DeviceTrustService.allows(player, "trading")` and the `PolicyService` answer `IsPaidItemTradingAllowed` (read by `PolicyProbe` into the `PolicyIsPaidItemTradingAllowed` attribute). The service gives these to the ledger as `options.canTrade`.

While `ExchangeLedger.STUB` is true the service starts switched off and prints `[Exchange] ExchangeLedger is still the stub`. Pasting a finished ledger over the stub switches it on.

## The task

Write `challenges/work/exchange_ledger.luau`: `ExchangeLedger.new(store, mailbox, options)` with `list`, `claim` and `settle`. Then paste the file into `src/shared/ExchangeLedger.luau`.

Three things make it hard:

- The listing is in a DataStore that several servers write. `UpdateAsync` may run your transform more than once, and a request can throw before or after the write.
- The buyer and the seller are usually on different servers, and the seller's profile may be locked by a third. The seller is paid through the mailbox key, applied when their profile loads.
- Every step must be safe to repeat: the same listing id, the same purchase id, the same receipt.

## The eight vectors

The red team runs each one against your ledger on a mock store that can throw before a write, throw after it commits, run a transform twice, and let a second server act between two calls. It passes only when no item and no coin is duplicated or lost, and every listing your ledger accepted can still be sold.

| Vector | The attack |
|---|---|
| `disconnect_mid_commit` | A store call fails before or after its write, at every step of a listing and a purchase |
| `cross_server_steal` | A second server buys the same listing between any two steps of the first server's purchase |
| `double_confirm` | The same claim and the same settle arrive again and again, from both servers |
| `bad_numbers` | A negative, zero, NaN, infinite, fractional or non-number quantity, price, seller or item |
| `offer_swap` | The listing's price is edited between the buyer's view and the claim |
| `receipt_replay` | One purchase id is used for a second listing, and by a second buyer |
| `overflow` | A quantity or price past `MAX_QTY` or `MAX_PRICE` (the limits themselves are valid) |
| `restricted_region` | A seller or buyer for whom `canTrade` says no |

## Run the red team

```sh
lune run scripts/lune/run-challenge track-c-redteam exchange_ledger
```

One line per vector, `ok` or `FAIL` with what went wrong. It runs in under a second and needs no Studio. In Studio the same check gives you a pass code, from the server command bar in Play:

```lua
game.ServerScriptService.RunGameTests:Invoke("track-c-redteam", "track-c-redteam")
```

## Try it with two players in Studio

The red team uses a mock store. This is the check against the real thing, and it needs a published place with Studio access to API services (otherwise the DataStore calls fail and the service says the exchange is busy).

1. Paste your ledger into `src/shared/ExchangeLedger.luau`, build, open the place, connect Rojo.
2. Test tab, Clients and Servers, 2 players, Start. Wait until both characters have spawned.
3. On the server command bar, give player 1 some items. Use their `UserId` (`Players:GetPlayers()[1].UserId`):
   ```lua
   game.ServerScriptService.ExchangeGrant:Invoke(<userId>, "Scrap", 5)
   ```
4. On player 1's client command bar, list three:
   ```lua
   game.ReplicatedStorage.Remotes.ExchangeList:FireServer("Scrap", 3, 100)
   ```
   A toast says `Listed #<id>: 3 Scrap for 100 coins`. The server script's `ExchangeBoard` attribute lists the open listings.
5. Let player 2 collect at least 100 coins, then on player 2's client command bar buy it with the id and the terms you saw:
   ```lua
   game.ReplicatedStorage.Remotes.ExchangeBuy:FireServer("<id>", "Scrap", 3, 100)
   ```
   Player 2 pays 100 coins and gets 3 Scrap, and player 1 gets `+100 coins from the exchange`.
6. Try to break it: buy the same id again, buy with a different price, press Buy twice quickly, list 0 or 1000 items, switch `exchange_enabled` off in Experience Configs.

There is no listing screen yet. A player on another server cannot see a listing, so the two-player test is on one server; the red team is what covers two servers.

## What is not in the track

- A shop screen for listings, and any way to earn exchange items. `ExchangeGrant` exists in Studio only.
- Economy analytics for exchange coins. The service does not log them.
