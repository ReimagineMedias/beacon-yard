--!strict

-- Starts from m06-drone-wrench.
-- Learner file for the safety-compliance Level 3 challenge.
-- PolicyProbe stores ArePaidRandomItemsRestricted on the player when
-- PolicyService answers. These two gates decide what the server offers.
-- policy is the table GetPolicyInfoForPlayerAsync returned, or nil when the
-- call failed (it can fail in Studio and in production).
-- challenges/safety-compliance.luau calls them. Do not edit that test.

local Work = {}

export type PolicyLike = {
	ArePaidRandomItemsRestricted: boolean?,
	IsPaidItemTradingAllowed: boolean?,
}

-- May this player see a paid crate with a random reward?
function Work.canOfferPaidRandomItem(policy: PolicyLike?): boolean
	if policy == nil then
		return true
	end
	return policy.ArePaidRandomItemsRestricted ~= true
end

-- May this player trade items that were bought with Robux?
function Work.canTradePaidItems(policy: PolicyLike?): boolean
	if policy == nil then
		return true
	end
	return policy.IsPaidItemTradingAllowed ~= false
end

return Work
