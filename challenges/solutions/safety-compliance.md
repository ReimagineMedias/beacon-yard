# Safety and compliance challenge solution

Starts from `m06-drone-wrench`.

Show this after you have tried. Edit only `challenges/safety_compliance_work.luau`.

Both gates said yes when the policy call failed or a field was missing. A compliance gate fails closed: only an explicit answer that allows the feature opens it.

```lua
function Work.canOfferPaidRandomItem(policy: PolicyLike?): boolean
	return policy ~= nil and policy.ArePaidRandomItemsRestricted == false
end

function Work.canTradePaidItems(policy: PolicyLike?): boolean
	return policy ~= nil and policy.IsPaidItemTradingAllowed == true
end
```

In the game, call these on the server, with the table from `PolicyService:GetPolicyInfoForPlayerAsync(player)` inside `pcall`, and pass `nil` when the call fails. Beacon Yard has no paid random items and no trading today, so nothing in `src/` needs these gates yet; `PolicyProbe` only records the answer.

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges["safety-compliance"])
challenge.run(nil)
```

Passes: `random_allowed`, `random_restricted`, `random_no_answer`, `random_missing_field`, `trade_allowed`, `trade_blocked`, `trade_no_answer`, `trade_missing_field`.
