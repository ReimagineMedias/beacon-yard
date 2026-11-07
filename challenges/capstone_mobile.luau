--!strict

-- Starts from m06-drone-wrench.
-- Not part of the default suite. Capstone project: mobile shop.

local Mobile = require(script.Parent:WaitForChild("work"):WaitForChild("capstone_mobile")) :: {
	thumbOk: (width: number, height: number) -> boolean,
	wrenchBindings: () -> { string },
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

local function has(list: { string }, name: string): boolean
	for _, item in list do
		if item == name then
			return true
		end
	end
	return false
end

return {
	name = "capstone-mobile",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		expect(ctx, "thumb_48", Mobile.thumbOk(48, 48), "48 by 48 is the minimum")
		expect(ctx, "thumb_large", Mobile.thumbOk(80, 64), "a larger button still passes")
		expect(ctx, "thumb_narrow", Mobile.thumbOk(47, 48) == false, "47 is under the minimum width")
		expect(ctx, "thumb_short", Mobile.thumbOk(48, 10) == false, "height 10 is the old bug")
		local bindings = Mobile.wrenchBindings()
		expect(ctx, "bind_touch", has(bindings, "Touch"), "WrenchSwing keeps the touch button")
		expect(ctx, "bind_f", has(bindings, "F"), "WrenchSwing keeps keyboard F")
		expect(ctx, "bind_r2", has(bindings, "ButtonR2"), "WrenchSwing keeps ButtonR2")
	end,
}
