--!strict

-- Starts from m06-drone-wrench.
-- Not part of the default suite. Asserts mobile_budgets_work.luau.

local Work = require(script.Parent:WaitForChild("mobile_budgets_work")) :: {
	textureCost: (width: number, height: number) -> number,
	radiiValid: (minRadius: number, targetRadius: number) -> boolean,
	streamingCanHide: (container: string, streamingEnabled: boolean) -> boolean,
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
	name = "mobile-budgets",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		local base = Work.textureCost(512, 512)
		expect(ctx, "texture_base", base == 1, "512 by 512 is the unit, got " .. tostring(base))
		local big = Work.textureCost(1024, 1024)
		expect(ctx, "texture_1024", big == 4, "1024 by 1024 has four times the pixels, got " .. tostring(big))
		local small = Work.textureCost(256, 256)
		expect(ctx, "texture_256", small == 0.25, "256 by 256 is a quarter, got " .. tostring(small))
		local strip = Work.textureCost(1024, 256)
		expect(
			ctx,
			"texture_strip",
			strip == 1,
			"1024 by 256 has as many pixels as 512 by 512, got " .. tostring(strip)
		)

		expect(ctx, "radii_default", Work.radiiValid(64, 1024) == true, "min 64 and target 1024 is valid")
		expect(
			ctx,
			"radii_equal",
			Work.radiiValid(64, 64) == false,
			"the target must be larger than the minimum, not equal"
		)
		expect(ctx, "radii_inverted", Work.radiiValid(256, 128) == false, "a target below the minimum is invalid")

		expect(
			ctx,
			"stream_workspace",
			Work.streamingCanHide("Workspace", true) == true,
			"Workspace parts stream in and out"
		)
		expect(
			ctx,
			"stream_replicated",
			Work.streamingCanHide("ReplicatedStorage", true) == false,
			"ReplicatedStorage does not stream"
		)
		expect(
			ctx,
			"stream_off",
			Work.streamingCanHide("Workspace", false) == false,
			"with StreamingEnabled off, streaming never hides a part"
		)
	end,
}
