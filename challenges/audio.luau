--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for the audio chapter: the mix rules as pure functions, so
-- nothing here plays a sound. Not part of the default suite.

local Mix = require(script.Parent:WaitForChild("work"):WaitForChild("audio_mix")) :: {
	bus: (kind: string) -> string,
	cueVolume: (cue: number, busName: string, mix: { [string]: number }, master: number) -> number,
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

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

return {
	name = "audio",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		for _, kind in { "buy", "deny", "toast", "announce" } do
			local got = Mix.bus(kind)
			expect(ctx, "bus_ui_" .. kind, got == "ui", kind .. " is an interface sound, got '" .. got .. "'")
		end
		for _, kind in { "coin", "swing", "hit", "start", "hurt" } do
			local got = Mix.bus(kind)
			expect(ctx, "bus_sfx_" .. kind, got == "sfx", kind .. " is a gameplay sound, got '" .. got .. "'")
		end
		local unknown = Mix.bus("somethingNew")
		expect(ctx, "bus_unknown_is_sfx", unknown == "sfx", "an unknown kind goes to sfx, got '" .. unknown .. "'")

		local mix = { sfx = 0.5, ui = 1 }
		local coin = Mix.cueVolume(0.8, "sfx", mix, 0.5)
		expect(ctx, "volume_multiplies", near(coin, 0.2), "0.8 * 0.5 * 0.5 is 0.2, got " .. tostring(coin))

		local missing = Mix.cueVolume(0.6, "music", mix, 1)
		expect(
			ctx,
			"missing_bus_is_one",
			near(missing, 0.6),
			"a bus missing from the mix counts as 1, got " .. tostring(missing)
		)

		local loud = Mix.cueVolume(0.9, "sfx", { sfx = 3 }, 1)
		expect(ctx, "volume_clamped_high", near(loud, 1), "volume stops at 1, got " .. tostring(loud))

		local negative = Mix.cueVolume(0.9, "sfx", { sfx = -1 }, 1)
		expect(ctx, "volume_clamped_low", near(negative, 0), "volume stops at 0, got " .. tostring(negative))

		local muted = Mix.cueVolume(0.9, "ui", mix, 0)
		expect(ctx, "master_zero_is_silent", near(muted, 0), "master 0 mutes everything, got " .. tostring(muted))
	end,
}
