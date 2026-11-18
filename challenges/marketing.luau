--!strict

-- Starts from m06-drone-wrench.
-- Not part of the default suite. Asserts marketing_work.luau with numbers
-- written by hand, so it needs no Creator Hub data and no ad spend.

local Work = require(script.Parent:WaitForChild("marketing_work")) :: {
	playThroughRate: (stats: { impressions: number, qualifiedPlays: number }) -> number,
	leader: (
		a: { impressions: number, qualifiedPlays: number },
		b: { impressions: number, qualifiedPlays: number },
		minImpressions: number
	) -> string,
	personalizationReady: (activeCount: number) -> boolean,
	joinedFromCampaign: (joinData: { LaunchData: string? }?, expected: string) -> boolean,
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
	return math.abs(a - b) < 1e-9
end

return {
	name = "marketing",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		local rate = Work.playThroughRate({ impressions = 1000, qualifiedPlays = 50 })
		expect(
			ctx,
			"rate_basic",
			near(rate, 0.05),
			"50 qualified plays in 1000 impressions is 0.05, got " .. tostring(rate)
		)
		local none = Work.playThroughRate({ impressions = 0, qualifiedPlays = 0 })
		expect(ctx, "rate_no_impressions", near(none, 0), "no impressions is a rate of 0, got " .. tostring(none))

		local a = { impressions = 1000, qualifiedPlays = 40 }
		local b = { impressions = 1000, qualifiedPlays = 60 }
		expect(ctx, "leader_b", Work.leader(a, b, 1000) == "b", "0.06 beats 0.04")
		expect(ctx, "leader_a", Work.leader(b, a, 1000) == "a", "the first thumbnail can lead too")
		local thin = { impressions = 999, qualifiedPlays = 90 }
		expect(
			ctx,
			"leader_too_few",
			Work.leader(thin, a, 1000) == "keep testing",
			"999 impressions is below the 1000 floor, so nobody leads"
		)
		expect(
			ctx,
			"leader_tie",
			Work.leader(a, { impressions = 2000, qualifiedPlays = 80 }, 1000) == "keep testing",
			"0.04 and 0.04 is a tie"
		)

		expect(ctx, "active_none", Work.personalizationReady(0) == false, "no active thumbnail is not enough")
		expect(
			ctx,
			"active_one",
			Work.personalizationReady(1) == false,
			"one active thumbnail never starts personalization"
		)
		expect(ctx, "active_two", Work.personalizationReady(2) == true, "2 is the smallest set")
		expect(ctx, "active_five", Work.personalizationReady(5) == true, "5 is the largest set")
		expect(ctx, "active_six", Work.personalizationReady(6) == false, "6 is more than the 5 allowed")

		expect(
			ctx,
			"campaign_match",
			Work.joinedFromCampaign({ LaunchData = "spring" }, "spring") == true,
			"the same LaunchData is a match"
		)
		expect(
			ctx,
			"campaign_other",
			Work.joinedFromCampaign({ LaunchData = "summer" }, "spring") == false,
			"different LaunchData is not a match"
		)
		expect(ctx, "campaign_no_data", Work.joinedFromCampaign({}, "spring") == false, "no LaunchData is not a match")
		expect(ctx, "campaign_nil", Work.joinedFromCampaign(nil, "spring") == false, "no join data is not a match")
	end,
}
