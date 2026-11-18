# Unit tests challenge solution

Starts from `m06-drone-wrench`.

Show this after you have tried. Edit only `challenges/unit_tests_work.luau`. `challenges/unit-tests.luau` is the test.

Three bugs: `trySpend` refuses an exact balance and accepts zero or negative amounts, `healthAfterHits` ignores the hit count and can go below 0, and `nextPhase` sends Cooldown back to Active instead of Idle.

```lua
function Rules.trySpend(balance: number, amount: number): (boolean, number)
	if amount <= 0 or balance < amount then
		return false, balance
	end
	return true, balance - amount
end

function Rules.healthAfterHits(maxHealth: number, damage: number, hits: number): number
	return math.max(0, maxHealth - damage * hits)
end

function Rules.nextPhase(phase: Phase, event: RoundEvent): Phase
	if phase == "Idle" and event == "start" then
		return "Active"
	end
	if phase == "Active" and event == "timeUp" then
		return "Cooldown"
	end
	if phase == "Cooldown" and event == "timeUp" then
		return "Idle"
	end
	return phase
end
```

`trySpend` now matches `DataService.trySpend`: `amount <= 0 or profile.coins < amount` refuses.

Run it from the server command bar during Play, or from the command bar in edit mode (it needs no services):

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges["unit-tests"])
challenge.run(nil)
```

Passes: `spend_enough`, `spend_exact`, `spend_short`, `spend_zero`, `spend_negative`, `hits_one`, `hits_two`, `hits_floor`, `phase_start`, `phase_active_up`, `phase_cooldown_up`, `phase_start_ignored`, `phase_idle_timeup`.

The same cases as Jest Roblox specs, once `m14-ship` adds the packages:

```lua
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local describe, it, expect = JestGlobals.describe, JestGlobals.it, JestGlobals.expect
local Rules = require(script.Parent.Parent.Rules)

describe("trySpend", function()
	it("buys with the exact balance", function()
		local ok, after = Rules.trySpend(40, 40)
		expect(ok).toBe(true)
		expect(after).toBe(0)
	end)
	it("refuses a negative amount", function()
		expect((Rules.trySpend(50, -10))).toBe(false)
	end)
end)
```
