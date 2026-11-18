--!strict

-- Starts from m06-drone-wrench.
-- Not part of the default suite. Asserts safety_compliance_work.luau with
-- policy tables written by hand, so it runs without PolicyService.
-- The rule under test: when the answer is missing, the gate stays shut.

local Work = require(script.Parent:WaitForChild("safety_compliance_work")) :: {
	canOfferPaidRandomItem: (policy: any) -> boolean,
	canTradePaidItems: (policy: any) -> boolean,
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
	name = "safety-compliance",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		expect(
			ctx,
			"random_allowed",
			Work.canOfferPaidRandomItem({ ArePaidRandomItemsRestricted = false }) == true,
			"false means the player may see paid random items"
		)
		expect(
			ctx,
			"random_restricted",
			Work.canOfferPaidRandomItem({ ArePaidRandomItemsRestricted = true }) == false,
			"true means the crate must not be offered"
		)
		expect(
			ctx,
			"random_no_answer",
			Work.canOfferPaidRandomItem(nil) == false,
			"a failed policy call must fail closed"
		)
		expect(ctx, "random_missing_field", Work.canOfferPaidRandomItem({}) == false, "a missing field is not a yes")

		expect(
			ctx,
			"trade_allowed",
			Work.canTradePaidItems({ IsPaidItemTradingAllowed = true }) == true,
			"true allows trading"
		)
		expect(
			ctx,
			"trade_blocked",
			Work.canTradePaidItems({ IsPaidItemTradingAllowed = false }) == false,
			"false blocks trading"
		)
		expect(ctx, "trade_no_answer", Work.canTradePaidItems(nil) == false, "a failed policy call must fail closed")
		expect(ctx, "trade_missing_field", Work.canTradePaidItems({}) == false, "a missing field is not a yes")
	end,
}
