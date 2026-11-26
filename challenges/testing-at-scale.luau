--!strict

-- Starts from m14-ship.
-- Level 3 check for the testing-at-scale lesson: migration corpus checks,
-- two-server session lock simulation, soak memory/frame gate and cloud CI
-- log verdict parsing.
-- Pure Luau: reads challenges/work/test_harness.luau only.

type Profile = {
	version: number,
	coins: number,
	speedOwned: boolean,
}

type Fixture = {
	name: string,
	raw: unknown,
	expectedCoins: number,
	expectedSpeed: boolean,
}

type CorpusReport = {
	passed: number,
	failed: number,
	errors: { string },
}

type LockStore = { [string]: { owner: string?, expiresAt: number, data: { coins: number } } }

type SoakSample = {
	heapKb: number,
	tickMs: number,
}

type SoakOptions = {
	warmupCount: number,
	maxGrowthPct: number,
	maxP95Ms: number,
}

type SoakVerdict = {
	ok: boolean,
	growthPct: number,
	p95Ms: number,
	reasons: { string },
}

type CloudVerdict = {
	ok: boolean,
	passed: number,
	failed: number,
	done: boolean,
}

type HarnessApi = {
	verifyCorpus: (fixtures: { Fixture }, migrateFn: (raw: unknown) -> Profile) -> CorpusReport,
	acquire: (store: LockStore, key: string, serverId: string, now: number, leaseSeconds: number) -> boolean,
	write: (
		store: LockStore,
		key: string,
		serverId: string,
		now: number,
		mutator: (data: { coins: number }) -> ()
	) -> boolean,
	release: (store: LockStore, key: string, serverId: string) -> boolean,
	evaluateSoak: (samples: { SoakSample }, opts: SoakOptions) -> SoakVerdict,
	parseCloudLog: (lines: { string }) -> CloudVerdict,
}

local Harness = require(script.Parent:WaitForChild("work"):WaitForChild("test_harness")) :: HarnessApi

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

local function goodMigrate(raw: unknown): Profile
	if typeof(raw) ~= "table" then
		return { version = 2, coins = 0, speedOwned = false }
	end
	local t = raw :: { [string]: unknown }
	local coins = 0
	if typeof(t.coins) == "number" and t.coins == t.coins and t.coins >= 0 and t.coins < math.huge then
		coins = math.floor(t.coins)
	end
	return {
		version = 2,
		coins = coins,
		speedOwned = t.speedOwned == true,
	}
end

local function nonIdempotentMigrate(raw: unknown): Profile
	local base = goodMigrate(raw)
	base.coins += 10
	return base
end

local function run(ctx: ChallengeCtx?)
	-- 1. Migration corpus: passes clean fixtures, catches non-idempotent migrator.
	local fixtures: { Fixture } = {
		{ name = "nil_new_player", raw = nil, expectedCoins = 0, expectedSpeed = false },
		{ name = "v1_decimal", raw = { coins = 45.9, speedOwned = true }, expectedCoins = 45, expectedSpeed = true },
		{ name = "corrupt_neg", raw = { coins = -20, speedOwned = "yes" }, expectedCoins = 0, expectedSpeed = false },
	}
	local clean = Harness.verifyCorpus(fixtures, goodMigrate)
	expect(
		ctx,
		"corpus_pass",
		clean.passed == 3 and clean.failed == 0 and #clean.errors == 0,
		string.format("expected 3 passed, 0 failed; got %d/%d", clean.passed, clean.failed)
	)

	local bad = Harness.verifyCorpus({
		{ name = "double_bonus", raw = { coins = 10, speedOwned = false }, expectedCoins = 20, expectedSpeed = false },
	}, nonIdempotentMigrate)
	expect(
		ctx,
		"corpus_idempotence",
		bad.failed == 1 and #bad.errors >= 1,
		"a migrator that adds 10 coins on every run must fail the idempotence check"
	)

	-- 2. Two-server session lock simulator.
	local store: LockStore = {}
	local lockA = Harness.acquire(store, "Player_42", "srvA", 100, 60)
	local lockBBlocked = Harness.acquire(store, "Player_42", "srvB", 110, 60)
	expect(
		ctx,
		"session_exclusive",
		lockA and not lockBBlocked,
		"Server B must not steal an active lock before expiry or release"
	)

	local wroteA = Harness.write(store, "Player_42", "srvA", 120, function(data)
		data.coins += 50
	end)
	local wroteBBlocked = Harness.write(store, "Player_42", "srvB", 120, function(data)
		data.coins += 500
	end)
	expect(
		ctx,
		"session_write_guard",
		wroteA and not wroteBBlocked and store["Player_42"].data.coins == 50,
		"only the lock holder may write, leaving coins at 50"
	)

	local wrongRelease = Harness.release(store, "Player_42", "srvB")
	local rightRelease = Harness.release(store, "Player_42", "srvA")
	local lockBAfter = Harness.acquire(store, "Player_42", "srvB", 125, 60)
	local staleAWrite = Harness.write(store, "Player_42", "srvA", 126, function(data)
		data.coins += 999
	end)
	expect(
		ctx,
		"session_handoff",
		not wrongRelease and rightRelease and lockBAfter and not staleAWrite and store["Player_42"].data.coins == 50,
		"Server B should acquire after Server A releases, and stale Server A writes must fail"
	)

	-- Lease expiry allows takeover even without release (crashed server).
	local takeover = Harness.acquire(store, "Player_42", "srvC", 200, 60)
	local expiredBWrite = Harness.write(store, "Player_42", "srvB", 201, function(data)
		data.coins += 1
	end)
	expect(ctx, "session_expiry", takeover and not expiredBWrite, "expired lease should allow Server C takeover")

	-- 3. Soak leak & frame-time gate.
	local healthy: { SoakSample } = {
		{ heapKb = 1000, tickMs = 18.0 }, -- warmup spike ignored
		{ heapKb = 2000, tickMs = 3.1 },
		{ heapKb = 2010, tickMs = 3.2 },
		{ heapKb = 2020, tickMs = 3.4 },
		{ heapKb = 2040, tickMs = 4.0 },
		{ heapKb = 2050, tickMs = 3.5 },
	}
	local vHealthy = Harness.evaluateSoak(healthy, { warmupCount = 1, maxGrowthPct = 5, maxP95Ms = 6 })
	expect(
		ctx,
		"soak_healthy",
		vHealthy.ok and math.abs(vHealthy.growthPct - 2.5) < 0.01 and math.abs(vHealthy.p95Ms - 4.0) < 0.01,
		string.format(
			"expected ok=true growth=2.5 p95=4.0, got ok=%s growth=%.2f p95=%.2f",
			tostring(vHealthy.ok),
			vHealthy.growthPct,
			vHealthy.p95Ms
		)
	)

	local leaky: { SoakSample } = {
		{ heapKb = 1000, tickMs = 2.0 },
		{ heapKb = 2000, tickMs = 2.5 },
		{ heapKb = 2300, tickMs = 9.0 },
	}
	local vLeaky = Harness.evaluateSoak(leaky, { warmupCount = 1, maxGrowthPct = 5, maxP95Ms = 6 })
	expect(
		ctx,
		"soak_leaky",
		not vLeaky.ok and vLeaky.growthPct > 10 and #vLeaky.reasons >= 2,
		"15% heap growth and 9 ms p95 should fail with two reasons"
	)

	local short = Harness.evaluateSoak(
		{ { heapKb = 1000, tickMs = 2.0 } },
		{ warmupCount = 1, maxGrowthPct = 5, maxP95Ms = 6 }
	)
	expect(ctx, "soak_short", not short.ok, "fewer than 2 post-warmup samples must fail")

	-- 4. Cloud CI log parser.
	local okLog = Harness.parseCloudLog({
		"Booting smoke task",
		"TEST PASS receipt_grants_once",
		"TEST PASS migration_v1",
		"TEST SUITE DONE",
	})
	expect(
		ctx,
		"cloud_log_pass",
		okLog.ok and okLog.passed == 2 and okLog.failed == 0 and okLog.done,
		"2 passes + DONE with 0 fails should pass"
	)

	local failLog = Harness.parseCloudLog({
		"TEST PASS migration_v1",
		"TEST FAIL receipt_replay: granted twice",
		"TEST SUITE DONE",
	})
	expect(
		ctx,
		"cloud_log_fail",
		not failLog.ok and failLog.passed == 1 and failLog.failed == 1 and failLog.done,
		"any TEST FAIL line must fail the CI verdict"
	)

	local truncatedLog = Harness.parseCloudLog({
		"TEST PASS migration_v1",
	})
	expect(
		ctx,
		"cloud_log_truncated",
		not truncatedLog.ok and not truncatedLog.done,
		"missing TEST SUITE DONE must fail"
	)

	local emptyLog = Harness.parseCloudLog({ "TEST SUITE DONE" })
	expect(ctx, "cloud_log_empty", not emptyLog.ok and emptyLog.passed == 0, "zero passed checks must not pass CI")

	print("TEST SUITE DONE")
end

return {
	name = "testing-at-scale",
	milestone = "m14-ship",
	run = run,
}
