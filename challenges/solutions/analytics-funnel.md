# Analytics, level 3: a new onboarding step

Starts from `m12-money`.

The check is `challenges/analytics-funnel.luau`. It calls the live `Analytics` module and your profile, so run it in Studio Play from the server command bar with `game.ServerScriptService.RunGameTests:Invoke("analytics-funnel", "analytics-opened-shop")`. The Course Runner requires the test inside the server script's require cache, so it sees the live services.

The funnel is the `ONBOARDING` list in `src/server/Analytics.luau`. A step's number is its position, so a new step in the middle renumbers everything after it.

1. Add the name to the type and the list:

```lua
export type OnboardingStep = "Joined" | "FirstCoin" | "StartedDrill" | "SurvivedDrill" | "OpenedShop" | "FirstPurchase"

local ONBOARDING: { OnboardingStep } = {
	"Joined",
	"FirstCoin",
	"StartedDrill",
	"SurvivedDrill",
	"OpenedShop",
	"FirstPurchase",
}
```

2. Log it where the shop opens, in `ShopService.start`:

```lua
prompt.Triggered:Connect(function(player: Player)
	Remotes.get("ShopOpen"):FireClient(player)
	Analytics.onboarding(player, "OpenedShop")
end)
```

Widen the `onboarding` type in ShopService's cast of `Analytics` to accept `"OpenedShop"`.

3. Read the funnel from the new date only. FirstPurchase moved from step 5 to step 6, so a date range that spans the change mixes the two meanings. The Creator Hub funnel docs say to set the range to start on the day you changed the steps.

A player who already logged FirstPurchase (saved `onboardingStep` 5 under the old numbering) will not log OpenedShop, because 5 is not below 5. That is correct for a funnel about new players. Existing players are not new.
