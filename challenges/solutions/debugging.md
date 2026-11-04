# Debugging challenge solution

Starts from `m04-two-sides`.

Show this after you have tried the breakpoint.

`challenges/debugging_branch.luau` is the broken branch. `challenges/debugging.luau` is the test. Do not change the test to make it pass.

The real rule in `CoinService` is: distance over 12 pays 0, and every closer pickup pays `coinValue` once.

```lua
function Branch.payout(distance: number, coinValue: number): number
	if distance > 12 then
		return 0
	end
	return coinValue
end
```

Distance 1 pays 5. Distance 12 pays 5. Distance 13 and 20 pay 0.

Run it from the server during Play so a server breakpoint can hit:

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges.debugging)
challenge.run(nil)
```

Output should show `TEST PASS payout_on_pad`, `payout_at_12`, `payout_past_12`, `payout_far`, and `payout_not_doubled`. This module is not called by `RunGameTests`.
