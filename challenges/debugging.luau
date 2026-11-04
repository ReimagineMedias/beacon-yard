--!strict

-- Starts from m04-two-sides.
-- Not part of the default suite. Require this module and call run.
-- It asserts the fix in debugging_branch.luau.

local Branch = require(script.Parent:WaitForChild("debugging_branch")) :: {
	payout: (distance: number, coinValue: number) -> number,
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
	name = "debugging",
	milestone = "m04-two-sides",
	run = function(ctx: ChallengeCtx?)
		local onPad = Branch.payout(1, 5)
		expect(ctx, "payout_on_pad", onPad == 5, "distance 1 paid " .. tostring(onPad) .. ", expected 5")

		local atEdge = Branch.payout(12, 5)
		expect(ctx, "payout_at_12", atEdge == 5, "distance 12 paid " .. tostring(atEdge) .. ", expected 5")

		local past = Branch.payout(13, 5)
		expect(ctx, "payout_past_12", past == 0, "distance 13 paid " .. tostring(past) .. ", expected 0")

		local far = Branch.payout(20, 5)
		expect(ctx, "payout_far", far == 0, "distance 20 paid " .. tostring(far) .. ", expected 0")

		local doubled = Branch.payout(1, 5)
		expect(ctx, "payout_not_doubled", doubled ~= 10, "a close pickup must not pay 10")
	end,
}
