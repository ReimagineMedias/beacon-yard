# Console and VR level 3: menus without dead ends, text for a TV

Starts from `m14-ship`.

The check is `challenges/console-vr.luau`. It is not part of the default suite, and it needs no gamepad, TV or headset: every function is pure. Edit `challenges/work/console_nav.luau`, not the test.

It draws Beacon Yard's real shop and settings panels at `m14-ship` as gamepad links. The shop is a column of five buttons, and B closes it (`CloseShop`). The settings panel has two toggles, no Close button and nothing bound to B, so both toggles are dead ends until B closes it too. A made-up pause menu adds a button with no way back and a link to a button that does not exist. The text check compares a 15.6 inch 1080p laptop at 60 cm with a 55 inch 1080p TV at 3 m, and the safe-area check uses a 1920 by 1080 screen.

## Solution

`work/console_nav.luau`

```lua
local function links(button: Button): { string }
	-- An empty string stands for "no link", so the list has no holes.
	return { button.up or "", button.down or "", button.left or "", button.right or "" }
end

function ConsoleNav.reachable(menu: Menu, start: string): { string }
	if menu.buttons[start] == nil then
		return {}
	end
	local seen = { [start] = true }
	local queue = { start }
	local found = {}
	while #queue > 0 do
		local name = table.remove(queue, 1) :: string
		table.insert(found, name)
		for _, nextName in links(menu.buttons[name]) do
			if menu.buttons[nextName] ~= nil and not seen[nextName] then
				seen[nextName] = true
				table.insert(queue, nextName)
			end
		end
	end
	table.sort(found)
	return found
end

function ConsoleNav.deadEnds(menu: Menu, start: string): { string }
	if menu.backCloses then
		return {}
	end
	local dead = {}
	for _, name in ConsoleNav.reachable(menu, start) do
		local safe = false
		for _, other in ConsoleNav.reachable(menu, name) do
			if table.find(menu.closers, other) then
				safe = true
				break
			end
		end
		if not safe then
			table.insert(dead, name)
		end
	end
	return dead
end

local function apparent(screen: Screen): number
	return screen.heightCm / screen.rows / screen.distanceCm
end

function ConsoleNav.sameLookPx(px: number, from: Screen, to: Screen): number
	return math.round(px * apparent(from) / apparent(to))
end

function ConsoleNav.inSafeArea(rect: Rect, screenW: number, screenH: number): boolean
	local mx, my = screenW * 0.05, screenH * 0.05
	return rect.x >= mx and rect.y >= my and rect.x + rect.w <= screenW - mx and rect.y + rect.h <= screenH - my
end
```

`reachable` is a breadth-first walk over the four links that skips names the menu does not have (an empty string is never a button name). `deadEnds` asks the same question from every reachable button: can a closer be reached from here? `apparent` is how tall one pixel looks from the seat, in centimetres of screen per centimetre of distance, so the ratio of two screens is the text size factor (about 1.42 from the laptop to the TV). `inSafeArea` keeps the rect out of the outer 5 percent on every side, which is 96 px from the sides and 54 px from the top and bottom of a 1920 by 1080 screen.

Passes: `nav_shop_reachable`, `nav_shop_safe`, `nav_settings_trapped`, `nav_settings_fixed`, `nav_ghost_ignored`, `nav_one_dead_end`, `nav_unlinked_close`, `nav_unknown_start`, `tv_button_text`, `tv_body_text`, `tv_reverse`, `tv_same_screen`, `safe_hud_corner`, `safe_hud_moved`, `safe_toasts`, `safe_shop`, `safe_edges_inclusive`, `safe_one_pixel_out`.
