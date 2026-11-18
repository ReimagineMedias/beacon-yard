# UI design level 3: contrast and scale

Starts from `m06-drone-wrench`.

The check is `challenges/ui-design.luau`. It is not part of the default suite, and it needs no player, no server and no Studio session beyond running the module. Edit `challenges/work/ui_design.luau`, not the test.

It checks the three functions against the shop's real colours: white on the Speed green (about 5.33 to 1) and on the Coin Pack gold (about 4.2 to 1), the Figma frame sizes 1280 by 720, and the 26 pixel bold button text at UiScale 1 and at the 0.65 floor.

## Solution

`work/ui_design.luau`

```lua
local function channel(value: number): number
	local c = value / 255
	if c <= 0.04045 then
		return c / 12.92
	end
	return ((c + 0.055) / 1.055) ^ 2.4
end

local function luminance(color: { number }): number
	return 0.2126 * channel(color[1] or 0) + 0.7152 * channel(color[2] or 0) + 0.0722 * channel(color[3] or 0)
end

function Design.contrastRatio(a: { number }, b: { number }): number
	local la, lb = luminance(a), luminance(b)
	local lighter, darker = math.max(la, lb), math.min(la, lb)
	return (lighter + 0.05) / (darker + 0.05)
end

function Design.toScale(px: number, framePx: number): number
	return math.round(px / framePx * 1000) / 1000
end

function Design.passes(ratio: number, textPx: number, bold: boolean): boolean
	local large = textPx >= 24 or (bold and textPx >= 18.66)
	return ratio >= (if large then 3 else 4.5)
end
```

Each colour channel is converted to linear light first: at or below 0.04045 divide by 12.92, otherwise use the 2.4 power curve. The ratio puts the lighter colour on top, so the order of the arguments never matters. `passes` treats 24 pixels, or 18.66 pixels in bold, as large text.

Passes: `ratio_extremes`, `ratio_order_free`, `ratio_speed`, `ratio_pack`, `scale_width`, `scale_height`, `pack_large_text`, `pack_small_phone`, `normal_text_needs_4_5`, `normal_text_passes`, `bold_threshold`, `not_bold_threshold`, `size_threshold`.
