# Badges, level 2: a Shield Save badge

Starts from `m12-money`.

The check is `challenges/badges.luau`. Run it in Studio Play from the server command bar with `game.ServerScriptService.RunGameTests:Invoke("badges")`. The Course Runner requires the test inside the server script's require cache, so it sees the live services.

A badge is an id, a key in `BadgeAwards`, and one call where the moment happens. The rules (id not 0, one try per session, enabled, not already owned, pcall on every call) are already in `BadgeAwards.award`, so a new badge reuses them.

1. In `src/shared/Ids.luau`, next to the other badges:

```lua
BADGE_SHIELD_SAVE = 0,
```

Add the same line to `Ids.local.example.luau`. In your own `Ids.local.luau`, put the badge id from Creator Hub (your experience > Engagement > Badges > Create a Badge).

2. In `src/server/BadgeAwards.luau`, widen the key type and the id table:

```lua
export type BadgeKey = "FIRST_DRILL" | "DRONE_DOWN" | "SHIELD_SAVE"

local BADGE_IDS: { [BadgeKey]: number } = {
	FIRST_DRILL = Ids.BADGE_FIRST_DRILL,
	DRONE_DOWN = Ids.BADGE_DRONE_DOWN,
	SHIELD_SAVE = Ids.BADGE_SHIELD_SAVE,
}
```

`BadgeAwards.start` now warns about `BADGE_SHIELD_SAVE` too while it is 0.

3. Award it where the shield breaks, in `DroneService.applyTouch`:

```lua
if shieldCharges(player) > 0 then
	player:SetAttribute("ShieldCharges", 0)
	feedback(player, "toast", "Shield broke")
	BadgeAwards.award(player, "SHIELD_SAVE")
	return
end
```

Require `BadgeAwards` at the top of DroneService the same way CombatService does.

`award` returns at once and does the web calls on its own thread, so the drone's Heartbeat step never waits for BadgeService.
