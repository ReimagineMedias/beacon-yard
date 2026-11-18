--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for the monetization chapter: the economy arithmetic as pure
-- functions, so no purchase prompt and no Robux are involved. Not part of the
-- default suite.

type EconomyConfig = {
	COIN_VALUE: number,
	SURVIVAL_BONUS: number,
}

local Economy = require(script.Parent:WaitForChild("work"):WaitForChild("economy_math")) :: {
	coinsPerRound: (config: EconomyConfig, pickups: number, survived: boolean) -> number,
	roundsToAfford: (price: number, income: number) -> number?,
	regionalFloor: (defaultPrice: number) -> number,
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

-- The numbers in Config.luau at m06-drone-wrench.
local CONFIG: EconomyConfig = { COIN_VALUE = 5, SURVIVAL_BONUS = 10 }

return {
	name = "monetization-economy",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		local survivor = Economy.coinsPerRound(CONFIG, 4, true)
		expect(
			ctx,
			"round_survivor",
			survivor == 30,
			"4 pickups and a survival is 30 coins, got " .. tostring(survivor)
		)

		local downed = Economy.coinsPerRound(CONFIG, 4, false)
		expect(ctx, "round_downed", downed == 20, "4 pickups without surviving is 20 coins, got " .. tostring(downed))

		local idle = Economy.coinsPerRound(CONFIG, 0, false)
		expect(ctx, "round_idle", idle == 0, "no pickups and no survival is 0 coins, got " .. tostring(idle))

		local bonusOnly = Economy.coinsPerRound({ COIN_VALUE = 5, SURVIVAL_BONUS = 25 }, 0, true)
		expect(
			ctx,
			"round_reads_config",
			bonusOnly == 25,
			"the bonus comes from the config table, got " .. tostring(bonusOnly)
		)

		local speed = Economy.roundsToAfford(25, 30)
		expect(ctx, "afford_speed", speed == 1, "Speed costs 25 and a round pays 30, got " .. tostring(speed))

		local both = Economy.roundsToAfford(65, 30)
		expect(ctx, "afford_both_round_up", both == 3, "65 coins at 30 a round is 3 rounds, got " .. tostring(both))

		local exact = Economy.roundsToAfford(60, 30)
		expect(ctx, "afford_exact", exact == 2, "60 coins at 30 a round is exactly 2, got " .. tostring(exact))

		expect(ctx, "afford_zero_income", Economy.roundsToAfford(25, 0) == nil, "an income of 0 never affords anything")
		expect(
			ctx,
			"afford_negative_income",
			Economy.roundsToAfford(25, -5) == nil,
			"a negative income never affords anything"
		)

		local floor250 = Economy.regionalFloor(250)
		expect(ctx, "floor_250", floor250 == 75, "30 percent of 250 is 75, got " .. tostring(floor250))

		local floor100 = Economy.regionalFloor(100)
		expect(ctx, "floor_100", floor100 == 30, "30 percent of 100 is 30, got " .. tostring(floor100))

		local floor33 = Economy.regionalFloor(33)
		expect(
			ctx,
			"floor_rounds_up",
			floor33 == 10,
			"30 percent of 33 is 9.9, rounded up to 10, got " .. tostring(floor33)
		)

		local floor1 = Economy.regionalFloor(1)
		expect(ctx, "floor_at_least_one", floor1 == 1, "a price never goes below 1, got " .. tostring(floor1))
	end,
}
