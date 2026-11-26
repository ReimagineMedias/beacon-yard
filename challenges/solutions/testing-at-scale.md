# Solution: testing-at-scale

Starts from `m14-ship`. Edit `challenges/work/test_harness.luau`, then run `game.ServerScriptService.RunGameTests:Invoke("testing-at-scale", "testing-at-scale-suite")` in the server command bar.

## Complete `challenges/work/test_harness.luau`

```luau
--!strict
--# selene: allow(unused_variable)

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

function TestHarness.verifyCorpus(fixtures: { Fixture }, migrateFn: (raw: unknown) -> Profile): CorpusReport
	local passed = 0
	local failed = 0
	local errors: { string } = {}

	for _, fixture in fixtures do
		local first = migrateFn(fixture.raw)
		local second = migrateFn(first)
		local validCoins = typeof(first.coins) == "number"
			and first.coins >= 0
			and first.coins == math.floor(first.coins)
		local matchesExpected = first.coins == fixture.expectedCoins and first.speedOwned == fixture.expectedSpeed
		local idempotent = second.version == first.version
			and second.coins == first.coins
			and second.speedOwned == first.speedOwned

		if validCoins and matchesExpected and idempotent then
			passed += 1
		else
			failed += 1
			table.insert(errors, fixture.name .. ": migration contract or idempotence failed")
		end
	end

	return {
		passed = passed,
		failed = failed,
		errors = errors,
	}
end

function TestHarness.acquire(
	store: LockStore,
	key: string,
	serverId: string,
	now: number,
	leaseSeconds: number
): boolean
	local existing = store[key]
	if existing == nil then
		store[key] = {
			owner = serverId,
			expiresAt = now + leaseSeconds,
			data = { coins = 0 },
		}
		return true
	end
	if existing.owner == nil or existing.owner == serverId or existing.expiresAt <= now then
		existing.owner = serverId
		existing.expiresAt = now + leaseSeconds
		return true
	end
	return false
end

function TestHarness.write(
	store: LockStore,
	key: string,
	serverId: string,
	now: number,
	mutator: (data: { coins: number }) -> ()
): boolean
	local entry = store[key]
	if entry == nil or entry.owner ~= serverId or now >= entry.expiresAt then
		return false
	end
	mutator(entry.data)
	return true
end

function TestHarness.release(store: LockStore, key: string, serverId: string): boolean
	local entry = store[key]
	if entry == nil or entry.owner ~= serverId then
		return false
	end
	entry.owner = nil
	return true
end

function TestHarness.evaluateSoak(samples: { SoakSample }, opts: SoakOptions): SoakVerdict
	local post: { SoakSample } = {}
	for i = opts.warmupCount + 1, #samples do
		table.insert(post, samples[i])
	end
	if #post < 2 then
		return {
			ok = false,
			growthPct = 0,
			p95Ms = 0,
			reasons = { "insufficient_samples" },
		}
	end

	local baseline = post[1].heapKb
	local finalHeap = post[#post].heapKb
	local growthPct = if baseline > 0 then ((finalHeap - baseline) / baseline) * 100 else 0

	local ticks: { number } = {}
	for _, sample in post do
		table.insert(ticks, sample.tickMs)
	end
	table.sort(ticks)
	local idx = math.max(1, math.min(#ticks, math.ceil(0.95 * #ticks)))
	local p95Ms = ticks[idx]

	local reasons: { string } = {}
	if growthPct > opts.maxGrowthPct then
		table.insert(reasons, "heap_growth")
	end
	if p95Ms > opts.maxP95Ms then
		table.insert(reasons, "p95_frame_time")
	end

	return {
		ok = #reasons == 0,
		growthPct = growthPct,
		p95Ms = p95Ms,
		reasons = reasons,
	}
end

function TestHarness.parseCloudLog(lines: { string }): CloudVerdict
	local passed = 0
	local failed = 0
	local done = false

	for _, line in lines do
		if string.sub(line, 1, 10) == "TEST PASS " then
			passed += 1
		elseif string.sub(line, 1, 10) == "TEST FAIL " then
			failed += 1
		elseif line == "TEST SUITE DONE" then
			done = true
		end
	end

	return {
		ok = done and failed == 0 and passed > 0,
		passed = passed,
		failed = failed,
		done = done,
	}
end

return TestHarness
```

## Why each check works

- `verifyCorpus` runs every historical fixture twice so a migration that adds coins or alters state on a second run is caught before it ships.
- `acquire`, `write` and `release` enforce single-owner leases with expiry, proving that a stale server cannot overwrite coins after handing off or timing out.
- `evaluateSoak` ignores warm-up allocations and checks both memory slope and tail latency (`p95Ms`), so cold-start allocations do not cause false alarms while real leaks fail CI.
- `parseCloudLog` requires a `TEST SUITE DONE` sentinel, zero `TEST FAIL` lines and at least one `TEST PASS` line, so truncated or empty cloud runs never show green.
