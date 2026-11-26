--!strict

-- Starts from m14-ship.
-- Level 3 check for the economy-design lesson: Expected Value, daily
-- source math, 30-day simulation and target-band validation in
-- work/economy_sim.luau. Pure Luau, no Roblox services.

type Outcome = {
	name: string,
	chance: number,
	value: number,
}

type Archetype = {
	drills: number,
	padsPerDrill: number,
	crawlersPerDrill: number,
	shieldsPerDay: number,
}

type Rates = {
	coinValue: number,
	survivalBonus: number,
	crawlerBounty: number,
	eventMultiplier: number,
}

type EconomyConfig = {
	rates: Rates,
	repairPerDrill: number,
	shieldPrice: number,
	upgrades: { number },
}

type SimResult = {
	totalEarned: number,
	totalSpent: number,
	balance: number,
	upgradesBought: number,
	sinkRatio: number,
	upkeepSpent: number,
}

type TargetBands = {
	minBalance: number,
	maxBalance: number,
	minSinkRatio: number,
	maxUpkeepShare: number,
}

local EconomySim = require(script.Parent:WaitForChild("work"):WaitForChild("economy_sim")) :: {
	expectedValue: (outcomes: { Outcome }) -> number,
	dailySource: (archetype: Archetype, rates: Rates) -> number,
	simulateDays: (archetype: Archetype, economy: EconomyConfig, days: number) -> SimResult,
	inTargetBands: (result: SimResult, bands: TargetBands) -> (boolean, string),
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

local function close(a: number, b: number): boolean
	return math.abs(a - b) < 1e-4
end

return {
	name = "economy-design",
	milestone = "m14-ship",
	run = function(ctx: ChallengeCtx?)
		local baseDrops: { Outcome } = {
			{ name = "ScrapBolt", chance = 0.70, value = 5 },
			{ name = "CopperCoil", chance = 0.20, value = 15 },
			{ name = "BeaconCore", chance = 0.10, value = 30 },
		}
		local ev = EconomySim.expectedValue(baseDrops)
		expect(ctx, "ev_baseline", close(ev, 9.5), "expected EV 9.5, got " .. tostring(ev))

		local eventDrops: { Outcome } = {
			{ name = "ScrapBolt", chance = 0.68, value = 5 },
			{ name = "CopperCoil", chance = 0.20, value = 15 },
			{ name = "BeaconCore", chance = 0.10, value = 30 },
			{ name = "GoldenRotor", chance = 0.02, value = 500 },
		}
		local eventEv = EconomySim.expectedValue(eventDrops)
		expect(ctx, "ev_event_drop", close(eventEv, 19.4), "expected EV 19.4, got " .. tostring(eventEv))

		local regular: Archetype = {
			drills = 10,
			padsPerDrill = 4,
			crawlersPerDrill = 1,
			shieldsPerDay = 1,
		}
		local normalRates: Rates = {
			coinValue = 5,
			survivalBonus = 10,
			crawlerBounty = 8,
			eventMultiplier = 1,
		}
		local rushRates: Rates = {
			coinValue = 5,
			survivalBonus = 10,
			crawlerBounty = 8,
			eventMultiplier = 2,
		}

		local dailyNormal = EconomySim.dailySource(regular, normalRates)
		expect(
			ctx,
			"daily_source_normal",
			close(dailyNormal, 380),
			"10 drills * 38 = 380, got " .. tostring(dailyNormal)
		)

		local dailyRush = EconomySim.dailySource(regular, rushRates)
		expect(
			ctx,
			"daily_source_rush_pads_only",
			close(dailyRush, 580),
			"only pads double (10 * (40 + 10 + 8) = 580), got " .. tostring(dailyRush)
		)

		local economy: EconomyConfig = {
			rates = normalRates,
			repairPerDrill = 10,
			shieldPrice = 40,
			upgrades = { 25, 80, 150, 260, 420, 680, 1050, 1600, 1800 },
		}
		local sim = EconomySim.simulateDays(regular, economy, 30)
		expect(
			ctx,
			"sim_totals",
			close(sim.totalEarned, 11400)
				and close(sim.totalSpent, 10265)
				and close(sim.balance, 1135)
				and sim.upgradesBought == 9,
			"expected earned 11400, spent 10265, balance 1135, 9 upgrades; got "
				.. tostring(sim.totalEarned)
				.. "/"
				.. tostring(sim.totalSpent)
				.. "/"
				.. tostring(sim.balance)
				.. "/"
				.. tostring(sim.upgradesBought)
		)
		expect(
			ctx,
			"sim_sink_ratio",
			close(sim.sinkRatio, 10265 / 11400),
			"sinkRatio should be totalSpent / totalEarned, got " .. tostring(sim.sinkRatio)
		)

		local bands: TargetBands = {
			minBalance = 100,
			maxBalance = 2000,
			minSinkRatio = 0.70,
			maxUpkeepShare = 0.5,
		}
		local okGood, reasonGood = EconomySim.inTargetBands(sim, bands)
		expect(
			ctx,
			"bands_healthy",
			okGood == true and reasonGood == "ok",
			"healthy sim should pass, got " .. reasonGood
		)

		local okInf, reasonInf = EconomySim.inTargetBands({
			totalEarned = 1000,
			totalSpent = 500,
			balance = 500,
			upgradesBought = 2,
			sinkRatio = 0.50,
			upkeepSpent = 300,
		}, bands)
		expect(ctx, "bands_inflation", okInf == false and reasonInf == "inflation", "0.50 ratio must return inflation")

		local okStarve, reasonStarve = EconomySim.inTargetBands({
			totalEarned = 1000,
			totalSpent = 900,
			balance = 100,
			upgradesBought = 2,
			sinkRatio = 0.90,
			upkeepSpent = 600,
		}, bands)
		expect(
			ctx,
			"bands_starved",
			okStarve == false and reasonStarve == "starved",
			"upkeep of 600 on 1000 earned is 0.6, above 0.5, so it must return starved"
		)

		local okTight, reasonTight = EconomySim.inTargetBands({
			totalEarned = 1000,
			totalSpent = 980,
			balance = 120,
			upgradesBought = 2,
			sinkRatio = 0.98,
			upkeepSpent = 300,
		}, bands)
		expect(
			ctx,
			"bands_high_sink_ok",
			okTight == true and reasonTight == "ok",
			"a 0.98 sink ratio with low upkeep is healthy, got " .. reasonTight
		)

		local okHigh, reasonHigh = EconomySim.inTargetBands({
			totalEarned = 20000,
			totalSpent = 16000,
			balance = 4000,
			upgradesBought = 9,
			sinkRatio = 0.80,
			upkeepSpent = 5000,
		}, bands)
		expect(
			ctx,
			"bands_balance_high",
			okHigh == false and reasonHigh == "balance-high",
			"4000 balance exceeds 2000 max"
		)
	end,
}
