--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for the UI design chapter. Pure functions, so nothing here
-- touches a player or the server. Not part of the default suite.

local Design = require(script.Parent:WaitForChild("work"):WaitForChild("ui_design")) :: {
	contrastRatio: (a: { number }, b: { number }) -> number,
	toScale: (px: number, framePx: number) -> number,
	passes: (ratio: number, textPx: number, bold: boolean) -> boolean,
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

local WHITE = { 255, 255, 255 }
local BLACK = { 0, 0, 0 }
local SPEED = { 28, 122, 78 }
local PACK = { 168, 112, 28 }

local function near(a: number, b: number, tolerance: number): boolean
	return math.abs(a - b) <= tolerance
end

return {
	name = "ui-design",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		local extreme = Design.contrastRatio(WHITE, BLACK)
		expect(ctx, "ratio_extremes", near(extreme, 21, 0.01), "white on black is 21 to 1, got " .. tostring(extreme))

		local flipped = Design.contrastRatio(BLACK, WHITE)
		expect(
			ctx,
			"ratio_order_free",
			near(flipped, 21, 0.01),
			"the order of the colours must not matter, got " .. tostring(flipped)
		)

		local speed = Design.contrastRatio(WHITE, SPEED)
		expect(
			ctx,
			"ratio_speed",
			near(speed, 5.33, 0.02),
			"white on the Speed green is about 5.33, got " .. tostring(speed)
		)

		local pack = Design.contrastRatio(WHITE, PACK)
		expect(
			ctx,
			"ratio_pack",
			near(pack, 4.2, 0.02),
			"white on the Coin Pack gold is about 4.2, got " .. tostring(pack)
		)

		local width = Design.toScale(400, 1280)
		local height = Design.toScale(480, 720)
		expect(ctx, "scale_width", width == 0.313, "400 of 1280 is 0.313, got " .. tostring(width))
		expect(ctx, "scale_height", height == 0.667, "480 of 720 is 0.667, got " .. tostring(height))

		-- The shop buttons are 26 px bold. UiScale shrinks them to 0.65 on a small phone.
		local big = 26
		local small = 26 * 0.65
		expect(ctx, "pack_large_text", Design.passes(pack, big, true), "4.2 passes as 26 px bold text")
		expect(ctx, "pack_small_phone", not Design.passes(pack, small, true), "4.2 fails as 16.9 px text")
		expect(ctx, "normal_text_needs_4_5", not Design.passes(4.49, 16, false), "4.49 fails for 16 px text")
		expect(ctx, "normal_text_passes", Design.passes(4.5, 16, false), "4.5 passes for 16 px text")
		expect(ctx, "bold_threshold", Design.passes(3, 18.66, true), "3 passes for 18.66 px bold text")
		expect(
			ctx,
			"not_bold_threshold",
			not Design.passes(3, 18.66, false),
			"18.66 px text that is not bold is not large"
		)
		expect(ctx, "size_threshold", Design.passes(3, 24, false), "3 passes for 24 px text")
	end,
}
