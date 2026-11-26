--!strict

-- Starts from m14-ship.
-- Level 3 check for the difficulty-and-balance lesson. Reads only
-- work/balance_curve.luau: integer hits-to-kill breakpoints, first-hit-at-t0
-- minimum TTK, sawtooth wave curves with player scaling and mobile/walk-speed
-- caps, and telemetry band classification.

type WaveSpec = {
	wave: number,
	drones: number,
	crawlers: number,
	droneSpeed: number,
	isBreather: boolean,
}

type TelemetrySummary = {
	survivalRate: number,
	medianDeathSeconds: number?,
}

local Balance = require(script.Parent:WaitForChild("work"):WaitForChild("balance_curve")) :: {
	BASE_WALK_SPEED: number,
	BASE_DRONE_SPEED: number,
	MAX_DRONE_SPEED: number,
	MAX_DRONES: number,
	MAX_CRAWLERS: number,
	hitsToKill: (maxHealth: number, damage: number) -> number,
	minTtkSeconds: (maxHealth: number, damage: number, cooldownSeconds: number) -> number,
	waveSpec: (waveIndex: number, playerCount: number) -> WaveSpec,
	classifyTelemetry: (summary: TelemetrySummary, targetMin: number, targetMax: number) -> string,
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

local function approx(a: number, b: number): boolean
	return math.abs(a - b) < 1e-4
end

local function run(ctx: ChallengeCtx?)
	expect(
		ctx,
		"htk_beacon_yard_values",
		Balance.hitsToKill(100, 34) == 3
			and Balance.hitsToKill(100, 33) == 4
			and Balance.hitsToKill(68, 34) == 2
			and Balance.hitsToKill(100, 15) == 7
			and Balance.hitsToKill(100, 10) == 10,
		"hitsToKill rounds up and catches the 34 vs 33 breakpoint cliff"
	)
	expect(
		ctx,
		"htk_edges",
		Balance.hitsToKill(0, 34) == 0 and Balance.hitsToKill(100, 0) == math.huge,
		"zero health needs 0 hits; non-positive damage needs math.huge"
	)

	expect(
		ctx,
		"min_ttk_first_hit_at_zero",
		approx(Balance.minTtkSeconds(100, 34, 0.4), 0.8)
			and approx(Balance.minTtkSeconds(68, 34, 0.4), 0.4)
			and approx(Balance.minTtkSeconds(100, 15, 1.0), 6.0)
			and approx(Balance.minTtkSeconds(30, 34, 0.4), 0.0),
		"minTtkSeconds uses (hits - 1) * cooldown because the first hit lands at t = 0"
	)

	local w1 = Balance.waveSpec(1, 1)
	expect(
		ctx,
		"wave_1_baseline",
		not w1.isBreather and w1.drones == 1 and w1.crawlers == 1 and approx(w1.droneSpeed, 12),
		"wave 1 solo matches Beacon Yard's baseline: 1 drone at 12 speed and 1 crawler"
	)

	local w2Solo = Balance.waveSpec(2, 1)
	local w2Squad = Balance.waveSpec(2, 5)
	expect(
		ctx,
		"wave_escalates_and_scales_players",
		not w2Solo.isBreather
			and w2Solo.crawlers == 2
			and approx(w2Solo.droneSpeed, 12.5)
			and w2Squad.crawlers == 4
			and w2Squad.crawlers > w2Solo.crawlers,
		"non-breather waves escalate speed and crawlers and scale with player count"
	)

	local w3 = Balance.waveSpec(3, 4)
	expect(
		ctx,
		"wave_3_breather",
		w3.isBreather and w3.drones == 1 and w3.crawlers == 2 and approx(w3.droneSpeed, Balance.BASE_DRONE_SPEED),
		"every 3rd wave is a breather that resets drone count and speed to baseline"
	)

	local wHigh = Balance.waveSpec(20, 20)
	expect(
		ctx,
		"wave_respects_caps",
		wHigh.drones == Balance.MAX_DRONES
			and wHigh.crawlers == Balance.MAX_CRAWLERS
			and approx(wHigh.droneSpeed, Balance.MAX_DRONE_SPEED)
			and wHigh.droneSpeed < Balance.BASE_WALK_SPEED,
		"high waves cap drones, crawlers and speed below BASE_WALK_SPEED"
	)

	expect(
		ctx,
		"telemetry_classification",
		Balance.classifyTelemetry({ survivalRate = 0.42, medianDeathSeconds = 18 }, 0.6, 0.8) == "too_hard"
			and Balance.classifyTelemetry({ survivalRate = 0.72, medianDeathSeconds = 7 }, 0.6, 0.8) == "too_hard"
			and Balance.classifyTelemetry({ survivalRate = 0.91, medianDeathSeconds = 30 }, 0.6, 0.8) == "too_easy"
			and Balance.classifyTelemetry({ survivalRate = 0.72, medianDeathSeconds = 22 }, 0.6, 0.8) == "in_band",
		"classifyTelemetry flags low survival or early spike deaths (< 10 s) as too_hard, high survival as too_easy, else in_band"
	)

	print("TEST SUITE DONE")
end

return {
	name = "difficulty-and-balance",
	milestone = "m14-ship",
	run = run,
}
