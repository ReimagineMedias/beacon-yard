--!strict

-- Starts from m14-ship.
-- Learner file. Console and the 10-foot screen: four pure rules a UI
-- scripter checks before a game goes to Xbox and PlayStation.
--   reachable(menu, start): the names of every button a gamepad can reach
--   from start by pressing up, down, left and right, start included,
--   sorted A to Z. A link to a name that is not in menu.buttons goes
--   nowhere. An unknown start gives an empty list.
--   deadEnds(menu, start): the reachable buttons from which the player
--   can never close the menu, sorted A to Z. If menu.backCloses is true
--   the B button closes it from anywhere, so the list is empty. Otherwise
--   a button is safe when a button named in menu.closers can be reached
--   from it (a closer itself is safe).
--   sameLookPx(px, from, to): the text size in pixels on screen `to` that
--   looks as big as px on screen `from`. Each screen is
--   { heightCm, rows, distanceCm }: the picture height, the pixel rows and
--   how far the player sits. Round to the nearest whole pixel.
--   inSafeArea(rect, screenW, screenH): true when the rect
--   { x, y, w, h } in pixels stays out of the outer 5 percent on every
--   side. Touching the 5 percent line counts as inside.
-- Do not edit console-vr.luau.

export type Button = {
	up: string?,
	down: string?,
	left: string?,
	right: string?,
}

export type Menu = {
	buttons: { [string]: Button },
	closers: { string },
	backCloses: boolean,
}

export type Screen = {
	heightCm: number,
	rows: number,
	distanceCm: number,
}

export type Rect = {
	x: number,
	y: number,
	w: number,
	h: number,
}

local ConsoleNav = {}

function ConsoleNav.reachable(menu: Menu, start: string): { string }
	return {}
end

function ConsoleNav.deadEnds(menu: Menu, start: string): { string }
	return {}
end

function ConsoleNav.sameLookPx(px: number, from: Screen, to: Screen): number
	return px
end

function ConsoleNav.inSafeArea(rect: Rect, screenW: number, screenH: number): boolean
	return true
end

return ConsoleNav
