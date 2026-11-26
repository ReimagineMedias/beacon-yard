--!strict

-- Starts from m14-ship.
-- Level 3 check for the console and VR lesson. Pure functions, so it needs
-- no player, no gamepad and no TV. The menus below are Beacon Yard's real
-- shop and settings panels at m14-ship, drawn as gamepad links: the shop
-- is a column of five buttons that B closes (CloseShop), and the settings
-- panel has two toggles, no Close button and nothing bound to B.
-- Not part of the default suite. Run it with
-- RunGameTests:Invoke("console-vr") (see challenges/README.md).
-- It reads only work/console_nav.luau.

type Button = {
	up: string?,
	down: string?,
	left: string?,
	right: string?,
}

type Menu = {
	buttons: { [string]: Button },
	closers: { string },
	backCloses: boolean,
}

type Screen = {
	heightCm: number,
	rows: number,
	distanceCm: number,
}

type Rect = {
	x: number,
	y: number,
	w: number,
	h: number,
}

local ConsoleNav = require(script.Parent:WaitForChild("work"):WaitForChild("console_nav")) :: {
	reachable: (menu: Menu, start: string) -> { string },
	deadEnds: (menu: Menu, start: string) -> { string },
	sameLookPx: (px: number, from: Screen, to: Screen) -> number,
	inSafeArea: (rect: Rect, screenW: number, screenH: number) -> boolean,
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local function expect(ctx: ChallengeCtx?, name: string, ok: boolean, reason: string)
	if ctx ~= nil and ctx.expect ~= nil then
		ctx.expect(name, ok, reason)
		return
	end
	if ok then
		print("TEST PASS " .. name)
	else
		print("TEST FAIL " .. name .. ": " .. reason)
	end
end

local function same(list: { string }, wanted: { string }): boolean
	if #list ~= #wanted then
		return false
	end
	for i, name in wanted do
		if list[i] ~= name then
			return false
		end
	end
	return true
end

local function show(list: { string }): string
	return "{" .. table.concat(list, ", ") .. "}"
end

-- ShopApp at m14-ship: Speed, Shield, Coin Pack, Speed Pass and Close in
-- one column. B closes the shop while it is open.
local SHOP: Menu = {
	buttons = {
		Speed = { down = "Shield" },
		Shield = { up = "Speed", down = "CoinPack" },
		CoinPack = { up = "Shield", down = "SpeedPass" },
		SpeedPass = { up = "CoinPack", down = "Close" },
		Close = { up = "SpeedPass" },
	},
	closers = { "Close" },
	backCloses = true,
}

-- SettingsGui at m14-ship: two toggles, no Close button, nothing on B.
local SETTINGS: Menu = {
	buttons = {
		ReducedMotion = { down = "LargeText" },
		LargeText = { up = "ReducedMotion" },
	},
	closers = {},
	backCloses = false,
}

local SETTINGS_FIXED: Menu = {
	buttons = SETTINGS.buttons,
	closers = {},
	backCloses = true,
}

-- A made-up pause menu with two bugs: Credits has no way back, and a
-- link points at a Ghost button that does not exist.
local PAUSE: Menu = {
	buttons = {
		Play = { down = "Options", left = "Ghost" },
		Options = { up = "Play", down = "Credits", right = "Close" },
		Credits = {},
		Close = { left = "Options" },
	},
	closers = { "Close" },
	backCloses = false,
}

-- The same menu with the Close button nobody links to.
local PAUSE_NO_EXIT: Menu = {
	buttons = {
		Play = { down = "Options" },
		Options = { up = "Play", down = "Credits" },
		Credits = {},
		Close = { up = "Play" },
	},
	closers = { "Close" },
	backCloses = false,
}

-- A 15.6 inch 1080p laptop at 60 cm, and a 55 inch 1080p TV at 3 m.
local LAPTOP: Screen = { heightCm = 19.4, rows = 1080, distanceCm = 60 }
local TV: Screen = { heightCm = 68.5, rows = 1080, distanceCm = 300 }

local function run(ctx: ChallengeCtx?)
	local shop = ConsoleNav.reachable(SHOP, "Speed")
	expect(
		ctx,
		"nav_shop_reachable",
		same(shop, { "Close", "CoinPack", "Shield", "Speed", "SpeedPass" }),
		"every shop button is reachable from Speed, got " .. show(shop)
	)
	expect(ctx, "nav_shop_safe", #ConsoleNav.deadEnds(SHOP, "Speed") == 0, "B closes the shop, so no dead ends")

	local settings = ConsoleNav.deadEnds(SETTINGS, "ReducedMotion")
	expect(
		ctx,
		"nav_settings_trapped",
		same(settings, { "LargeText", "ReducedMotion" }),
		"with no Close button and no B, both toggles are dead ends, got " .. show(settings)
	)
	expect(
		ctx,
		"nav_settings_fixed",
		#ConsoleNav.deadEnds(SETTINGS_FIXED, "ReducedMotion") == 0,
		"once B closes settings there are no dead ends"
	)

	local pause = ConsoleNav.reachable(PAUSE, "Play")
	expect(
		ctx,
		"nav_ghost_ignored",
		same(pause, { "Close", "Credits", "Options", "Play" }),
		"a link to a missing button goes nowhere, got " .. show(pause)
	)
	local pauseDead = ConsoleNav.deadEnds(PAUSE, "Play")
	expect(
		ctx,
		"nav_one_dead_end",
		same(pauseDead, { "Credits" }),
		"only Credits cannot reach Close, got " .. show(pauseDead)
	)
	local noExit = ConsoleNav.deadEnds(PAUSE_NO_EXIT, "Play")
	expect(
		ctx,
		"nav_unlinked_close",
		same(noExit, { "Credits", "Options", "Play" }),
		"Close exists but nothing links to it, so every reachable button is a dead end, got " .. show(noExit)
	)
	expect(ctx, "nav_unknown_start", #ConsoleNav.reachable(SHOP, "Nope") == 0, "an unknown start reaches nothing")

	local big = ConsoleNav.sameLookPx(24, LAPTOP, TV)
	local body = ConsoleNav.sameLookPx(18, LAPTOP, TV)
	local back = ConsoleNav.sameLookPx(34, TV, LAPTOP)
	expect(ctx, "tv_button_text", big == 34, "24 px on the laptop needs 34 px on the TV, got " .. tostring(big))
	expect(ctx, "tv_body_text", body == 25, "18 px on the laptop needs 25 px on the TV, got " .. tostring(body))
	expect(ctx, "tv_reverse", back == 24, "34 px on the TV looks like 24 px on the laptop, got " .. tostring(back))
	expect(ctx, "tv_same_screen", ConsoleNav.sameLookPx(20, TV, TV) == 20, "the same screen needs the same size")

	-- 1920 by 1080: the safe area starts 96 px in from the sides and 54 px
	-- from the top and bottom.
	expect(
		ctx,
		"safe_hud_corner",
		not ConsoleNav.inSafeArea({ x = 16, y = 72, w = 460, h = 220 }, 1920, 1080),
		"the HUD panel 16 px from the left edge is in the outer 5 percent"
	)
	expect(
		ctx,
		"safe_hud_moved",
		ConsoleNav.inSafeArea({ x = 96, y = 72, w = 460, h = 220 }, 1920, 1080),
		"moved to x = 96 the HUD panel is safe"
	)
	expect(
		ctx,
		"safe_toasts",
		not ConsoleNav.inSafeArea({ x = 730, y = 890, w = 460, h = 170 }, 1920, 1080),
		"toasts 20 px above the bottom edge are in the outer 5 percent"
	)
	expect(
		ctx,
		"safe_shop",
		ConsoleNav.inSafeArea({ x = 680, y = 95, w = 560, h = 890 }, 1920, 1080),
		"the centred shop at UiScale 1.4 fits inside the safe area"
	)
	expect(
		ctx,
		"safe_edges_inclusive",
		ConsoleNav.inSafeArea({ x = 96, y = 54, w = 1728, h = 972 }, 1920, 1080),
		"a rect exactly on the 5 percent lines is inside"
	)
	expect(
		ctx,
		"safe_one_pixel_out",
		not ConsoleNav.inSafeArea({ x = 95, y = 54, w = 10, h = 10 }, 1920, 1080),
		"one pixel past the line is outside"
	)

	print("TEST SUITE DONE")
end

return {
	name = "console-vr",
	milestone = "m14-ship",
	run = run,
}
