# Game design level 3: an onboarding funnel

Starts from `m06-drone-wrench`.

The check is `challenges/game-design.luau`. It is not part of the default suite. You edit `challenges/work/onboarding_funnel.luau`. The test passes in its own log function, so nothing is sent to analytics.

```lua
require(game.ReplicatedStorage.GameTests.challenges["game-design"]).run(nil)
```

- `funnel_steps`: `STEPS` starts with `joined` and lists `first_coin` before `drill_started`, with no more than 10 steps.
- `funnel_once`: `joined`, `first_coin`, `first_coin` again, an unknown `dance`, then `joined` again log exactly two events. The stock file logs all five.
- `funnel_numbers`: each event carries its position in `STEPS`. The stock file always sends 1.
- `funnel_per_player`: a second tracker logs its own steps.

## Sketch

`work/onboarding_funnel.luau`

```lua
export type LogStep = (step: number, stepName: string) -> ()

export type Tracker = {
	reach: (stepName: string) -> (),
}

local Funnel = {}

Funnel.STEPS = { "joined", "first_coin", "drill_started", "first_purchase" }

function Funnel.new(log: LogStep): Tracker
	local logged: { [string]: boolean } = {}
	local tracker = {}
	function tracker.reach(stepName: string)
		local step = table.find(Funnel.STEPS, stepName)
		if step == nil or logged[stepName] then
			return
		end
		logged[stepName] = true
		log(step, stepName)
	end
	return tracker
end

return Funnel
```

To use it in the game, create one tracker per player in `PlayerAdded`, with a log function that calls `AnalyticsService:LogOnboardingFunnelStepEvent(player, step, stepName)` inside `pcall`, the way `Analytics.log` already guards `LogCustomEvent`. Call `reach("first_coin")` next to `Analytics.log(player, "coin_collected", amount)` in `CoinService`, and `reach("drill_started")` next to `round_started` in `RoundService`. The tracker only remembers this session. A player who finished onboarding on an earlier visit would log `joined` again, so a shipped game stores the furthest step in the profile.
