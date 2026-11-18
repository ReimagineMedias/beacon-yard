# Audio level 3: mix buses

Starts from `m06-drone-wrench`.

The check is `challenges/audio.luau`. It is not part of the default suite and plays no sound. Edit `challenges/work/audio_mix.luau`, not the test.

The idea is the one a game audio designer starts with: every cue belongs to a bus, and a cue's final volume is the product of three numbers, never more than 1. In the audio graph the buses are `AudioFader` objects, and the player's settings change one number each. Planning the rules as plain functions first means the graph is only wiring.

## Solution

`work/audio_mix.luau`

```lua
local UI_KINDS: { [string]: boolean } = {
	buy = true,
	deny = true,
	toast = true,
	announce = true,
}

function Mix.bus(kind: string): string
	if UI_KINDS[kind] then
		return "ui"
	end
	return "sfx"
end

function Mix.cueVolume(cue: number, busName: string, mix: { [string]: number }, master: number): number
	local busVolume = mix[busName] or 1
	return math.clamp(cue * busVolume * master, 0, 1)
end
```

A kind that is not in the list falls through to `sfx`, so a new Feedback kind added later still plays. `math.clamp` keeps a bus set to 3, or a negative one, inside the 0 to 1 range this mix plays at, so no setting can make a cue louder than it was authored.

Passes: `bus_ui_buy`, `bus_ui_deny`, `bus_ui_toast`, `bus_ui_announce`, `bus_sfx_coin`, `bus_sfx_swing`, `bus_sfx_hit`, `bus_sfx_start`, `bus_sfx_hurt`, `bus_unknown_is_sfx`, `volume_multiplies`, `missing_bus_is_one`, `volume_clamped_high`, `volume_clamped_low`, `master_zero_is_silent`.
