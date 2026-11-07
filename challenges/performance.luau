--!strict

-- Starts from m06-drone-wrench.
-- Not part of the default suite. Asserts performance_work.particlesPerSecond.

local Work = require(script.Parent:WaitForChild("performance_work")) :: {
	particlesPerSecond: (crystalRate: number, padCount: number, padRate: number, lampRate: number) -> number,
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

return {
	name = "performance",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		local yard = Work.particlesPerSecond(10, 6, 4, 8)
		expect(
			ctx,
			"yard_particles",
			yard == 42,
			"crystal 10, six pads at 4, lamp 8 should be 42, got " .. tostring(yard)
		)

		local onePad = Work.particlesPerSecond(10, 1, 4, 8)
		expect(ctx, "one_pad", onePad == 22, "one pad should be 22, got " .. tostring(onePad))

		local idleLampOnly = Work.particlesPerSecond(0, 0, 4, 8)
		expect(
			ctx,
			"lamp_only",
			idleLampOnly == 8,
			"zero pads and a lamp of 8 should be 8, got " .. tostring(idleLampOnly)
		)
	end,
}
