--!strict

-- Starts from m06-drone-wrench.
-- Not part of the default suite. Asserts live_ops_work.safeToLeaveOldServers.
-- The field set has to match. A shared "coins" field is not enough.

local Work = require(script.Parent:WaitForChild("live_ops_work")) :: {
	safeToLeaveOldServers: (oldFields: { string }, newFields: { string }) -> boolean,
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local CURRENT = { "coins", "speedOwned", "sessionJob", "sessionAt" }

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
	name = "live-ops",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		local unchanged = Work.safeToLeaveOldServers(CURRENT, CURRENT)
		expect(ctx, "same_shape", unchanged == true, "the current four fields can stay up together")

		local added =
			Work.safeToLeaveOldServers(CURRENT, { "coins", "speedOwned", "sessionJob", "sessionAt", "shieldOwned" })
		expect(ctx, "new_required_field", added == false, "a new required field needs the outdated servers restarted")

		local dropped =
			Work.safeToLeaveOldServers({ "coins", "speedOwned", "sessionJob", "sessionAt", "shieldOwned" }, CURRENT)
		expect(
			ctx,
			"old_extra_field",
			dropped == false,
			"an old server that still writes an extra field is a shape change"
		)

		local coinsOnly = Work.safeToLeaveOldServers({ "coins" }, { "coins", "speedOwned" })
		expect(ctx, "coins_is_not_enough", coinsOnly == false, "sharing coins does not make the shapes equal")

		local reordered = Work.safeToLeaveOldServers(
			{ "sessionAt", "sessionJob", "speedOwned", "coins" },
			{ "coins", "speedOwned", "sessionJob", "sessionAt" }
		)
		expect(ctx, "order_does_not_matter", reordered == true, "the same names in another order are the same shape")

		local emptyNew = Work.safeToLeaveOldServers(CURRENT, {})
		expect(ctx, "empty_rejected", emptyNew == false, "an empty field list is a different shape")
	end,
}
