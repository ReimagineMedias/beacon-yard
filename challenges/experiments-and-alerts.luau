--!strict

-- Starts from m14-ship.
-- Level 3 check for the experiments-and-alerts lesson: the price guard, the
-- readout decision and the alert rule, as pure functions in
-- work/experiment_rules.luau. Every number is written by hand, so it needs
-- no experiment, no Creator Hub data and no published place. Not part of
-- the default suite.

type Interval = { lift: number, lower: number, upper: number }
type Readout = {
	daysRun: number,
	plannedDays: number,
	srm: boolean,
	goal: Interval,
	guardrails: { [string]: Interval },
}

local Rules = require(script.Parent:WaitForChild("work"):WaitForChild("experiment_rules")) :: {
	speedPrice: (raw: unknown, default: number, min: number, max: number) -> number,
	significant: (result: Interval) -> boolean,
	decide: (readout: Readout) -> (string, string?),
	durationValid: (granularity: string, duration: number) -> boolean,
	alertFires: (points: { number }, above: number, duration: number) -> boolean,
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

-- Config.SPEED_PRICE at m14-ship, and the bounds the lesson picks.
local DEFAULT, MIN, MAX = 25, 10, 60

local UP: Interval = { lift = 2.37, lower = 0.55, upper = 4.19 }
local DOWN: Interval = { lift = -3, lower = -5, upper = -1 }
local FLAT: Interval = { lift = 1, lower = -0.5, upper = 2.5 }

local function readout(overrides: { [string]: any }): Readout
	local base: { [string]: any } = {
		daysRun = 14,
		plannedDays = 14,
		srm = false,
		goal = UP,
		guardrails = {},
	}
	for key, value in overrides do
		base[key] = value
	end
	return base :: any
end

local function decision(r: Readout): string
	local verdict, detail = Rules.decide(r)
	if detail ~= nil then
		return verdict .. " " .. detail
	end
	return verdict
end

return {
	name = "experiments-and-alerts",
	milestone = "m14-ship",
	run = function(ctx: ChallengeCtx?)
		-- The price guard.
		expect(ctx, "price_variant", Rules.speedPrice(20, DEFAULT, MIN, MAX) == 20, "a variant of 20 is a fine price")
		expect(
			ctx,
			"price_rounds",
			Rules.speedPrice(20.4, DEFAULT, MIN, MAX) == 20 and Rules.speedPrice(20.6, DEFAULT, MIN, MAX) == 21,
			"prices are whole coins: 20.4 is 20 and 20.6 is 21"
		)
		expect(ctx, "price_nil", Rules.speedPrice(nil, DEFAULT, MIN, MAX) == DEFAULT, "no value is the default")
		expect(
			ctx,
			"price_text",
			Rules.speedPrice("20", DEFAULT, MIN, MAX) == DEFAULT,
			"a string from a typo in the config is not a price"
		)
		expect(ctx, "price_nan", Rules.speedPrice(0 / 0, DEFAULT, MIN, MAX) == DEFAULT, "NaN is not a price")
		expect(
			ctx,
			"price_clamped",
			Rules.speedPrice(5, DEFAULT, MIN, MAX) == MIN and Rules.speedPrice(500, DEFAULT, MIN, MAX) == MAX,
			"5 is raised to 10 and 500 is lowered to 60"
		)

		-- Significance.
		expect(ctx, "sig_up", Rules.significant(UP) == true, "0.55% to 4.19% is entirely above 0")
		expect(ctx, "sig_down", Rules.significant(DOWN) == true, "-5% to -1% is entirely below 0")
		expect(ctx, "sig_overlap", Rules.significant(FLAT) == false, "-0.5% to 2.5% overlaps 0")
		expect(
			ctx,
			"sig_touch",
			Rules.significant({ lift = 1, lower = 0, upper = 2 }) == false,
			"an interval that starts at exactly 0 still overlaps it"
		)

		-- The decision.
		expect(
			ctx,
			"decide_srm_first",
			decision(readout({ srm = true, daysRun = 3 })) == "restart",
			"a sample ratio mismatch spoils the data, whatever else is true; got "
				.. decision(readout({ srm = true, daysRun = 3 }))
		)
		expect(
			ctx,
			"decide_wait",
			decision(readout({ daysRun = 10 })) == "wait",
			"10 of 14 planned days is too early; got " .. decision(readout({ daysRun = 10 }))
		)
		expect(
			ctx,
			"decide_flat",
			decision(readout({ goal = FLAT })) == "keep control",
			"a goal that is not significant is no evidence; got " .. decision(readout({ goal = FLAT }))
		)
		expect(
			ctx,
			"decide_down",
			decision(readout({ goal = DOWN })) == "keep control",
			"a goal that is significantly down keeps the control; got " .. decision(readout({ goal = DOWN }))
		)
		local tradeOff = readout({ guardrails = { playtime = DOWN, d1Retention = DOWN, arpu = FLAT } })
		expect(
			ctx,
			"decide_trade_off",
			decision(tradeOff) == "trade-off d1Retention",
			"two guardrails are significantly down; the first in alphabetical order is d1Retention; got "
				.. decision(tradeOff)
		)
		local noisyGuard = readout({ guardrails = { d1Retention = { lift = -1, lower = -3, upper = 1 } } })
		expect(
			ctx,
			"decide_ship_noisy_guardrail",
			decision(noisyGuard) == "ship variant",
			"a guardrail that dips but is not significant does not block; got " .. decision(noisyGuard)
		)
		expect(
			ctx,
			"decide_ship",
			decision(readout({})) == "ship variant",
			"a significant goal and no guardrail down ships; got " .. decision(readout({}))
		)

		-- Alert durations.
		expect(ctx, "duration_minute_5", Rules.durationValid("minute", 5) == true, "5 is the minute minimum")
		expect(ctx, "duration_minute_4", Rules.durationValid("minute", 4) == false, "4 minutes is too short")
		expect(ctx, "duration_hour_1", Rules.durationValid("hour", 1) == true, "1 is fine above minute granularity")
		expect(ctx, "duration_day_10", Rules.durationValid("day", 10) == true, "10 is the most")
		expect(ctx, "duration_day_11", Rules.durationValid("day", 11) == false, "11 is more than 10")
		expect(ctx, "duration_zero", Rules.durationValid("hour", 0) == false, "0 checks is not a duration")
		expect(ctx, "duration_fraction", Rules.durationValid("hour", 2.5) == false, "a duration is a whole number")

		-- Alert firing.
		expect(
			ctx,
			"alert_fires",
			Rules.alertFires({ 1, 1.2, 6, 7, 8, 9, 6 }, 5, 5) == true,
			"the last five points (6, 7, 8, 9, 6) are all above 5"
		)
		expect(
			ctx,
			"alert_broken_run",
			Rules.alertFires({ 6, 7, 8, 4, 9 }, 5, 5) == false,
			"the 4 breaks the run of five"
		)
		expect(ctx, "alert_too_few", Rules.alertFires({ 6, 7 }, 5, 5) == false, "two points cannot make a run of five")
		expect(ctx, "alert_strict", Rules.alertFires({ 5, 5, 5 }, 5, 1) == false, "exactly 5 is not above 5")
		expect(ctx, "alert_empty", Rules.alertFires({}, 5, 1) == false, "no data fires nothing")
	end,
}
