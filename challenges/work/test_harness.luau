--!strict
--# selene: allow(unused_variable)

-- Starts from m14-ship.
-- Learner file. Testing at scale: migration fixture corpus checks,
-- two-server session lock simulation, soak heap/frame gate and cloud CI
-- log verdict parsing.
-- Do not edit testing-at-scale.luau.

export type Profile = {
	version: number,
	coins: number,
	speedOwned: boolean,
}

export type Fixture = {
	name: string,
	raw: unknown,
	expectedCoins: number,
	expectedSpeed: boolean,
}

export type CorpusReport = {
	passed: number,
	failed: number,
	errors: { string },
}

export type LockEntry = {
	owner: string?,
	expiresAt: number,
	data: { coins: number },
}

export type LockStore = { [string]: LockEntry }

export type SoakSample = {
	heapKb: number,
	tickMs: number,
}

export type SoakOptions = {
	warmupCount: number,
	maxGrowthPct: number,
	maxP95Ms: number,
}

export type SoakVerdict = {
	ok: boolean,
	growthPct: number,
	p95Ms: number,
	reasons: { string },
}

export type CloudVerdict = {
	ok: boolean,
	passed: number,
	failed: number,
	done: boolean,
}

local TestHarness = {}

-- Run every fixture through migrateFn, verify coins and speedOwned match
-- expectations, verify coins is a non-negative integer, and verify
-- idempotence (running migrateFn a second time on its own output produces
-- the exact same version, coins and speedOwned).
function TestHarness.verifyCorpus(fixtures: { Fixture }, migrateFn: (raw: unknown) -> Profile): CorpusReport
	return {
		passed = 0,
		failed = #fixtures,
		errors = { "not implemented" },
	}
end

-- Two-server session lock store simulator.
-- acquire: creates the key if missing (coins = 0). Succeeds if owner is nil,
-- already equals serverId, or expiresAt <= now. Sets owner = serverId and
-- expiresAt = now + leaseSeconds. Returns true on lock, false if held by another.
function TestHarness.acquire(
	store: LockStore,
	key: string,
	serverId: string,
	now: number,
	leaseSeconds: number
): boolean
	store[key] = {
		owner = serverId,
		expiresAt = now + leaseSeconds,
		data = if store[key] then store[key].data else { coins = 0 },
	}
	return true
end

-- write: only succeeds when key exists, owner == serverId, and now < expiresAt.
-- Calls mutator(entry.data) when allowed and returns true; otherwise false.
function TestHarness.write(
	store: LockStore,
	key: string,
	serverId: string,
	now: number,
	mutator: (data: { coins: number }) -> ()
): boolean
	local entry = store[key]
	if entry == nil then
		return false
	end
	mutator(entry.data)
	return true
end

-- release: clears owner to nil only if entry exists and owner == serverId.
function TestHarness.release(store: LockStore, key: string, serverId: string): boolean
	local entry = store[key]
	if entry == nil then
		return false
	end
	entry.owner = nil
	return true
end

-- Evaluate soak samples after skipping `opts.warmupCount` initial samples.
-- Needs at least 2 post-warmup samples (otherwise ok = false, reason "insufficient_samples").
-- growthPct = ((lastHeap - firstPostWarmupHeap) / firstPostWarmupHeap) * 100.
-- p95Ms = the ceil(0.95 * n)-th smallest tickMs among post-warmup samples.
-- ok is true iff growthPct <= opts.maxGrowthPct and p95Ms <= opts.maxP95Ms.
function TestHarness.evaluateSoak(samples: { SoakSample }, opts: SoakOptions): SoakVerdict
	return {
		ok = true,
		growthPct = 0,
		p95Ms = 0,
		reasons = {},
	}
end

-- Parse Luau Execution log lines.
-- Count lines starting with "TEST PASS " and "TEST FAIL ", and check for
-- an exact "TEST SUITE DONE" line. ok is true iff done == true, failed == 0,
-- and passed > 0.
function TestHarness.parseCloudLog(lines: { string }): CloudVerdict
	return {
		ok = false,
		passed = 0,
		failed = 0,
		done = false,
	}
end

return TestHarness
