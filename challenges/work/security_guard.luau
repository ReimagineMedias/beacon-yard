--!strict
--# selene: allow(unused_variable)

-- Starts from m14-ship.
-- Learner file. Security at scale: one validation layer for every remote
-- (token bucket rate limit, schema check, permission check, kill switch),
-- cross-server strike merging, and a server-side Device Trust policy.
-- Do not edit security-at-scale.luau.

export type Bucket = {
	capacity: number,
	refillRate: number,
	tokens: number,
	lastRefill: number,
}

export type RemoteSpec = {
	capacity: number,
	refillRate: number,
	validate: (args: { unknown }) -> boolean,
	authorize: ((userId: number, args: { unknown }) -> boolean)?,
}

export type DispatchResult = {
	ok: boolean,
	reason: string?,
}

export type StrikeEntry = {
	id: string,
	kind: string,
	weight: number,
	at: number,
}

export type TrustLevel = "Pending" | "Unknown" | "None" | "Standard" | "Full"
export type FeatureName = "play" | "trade" | "ranked"

local SecurityGuard = {}

-- Create a full token bucket starting at `now`.
function SecurityGuard.newBucket(capacity: number, refillRate: number, now: number): Bucket
	return {
		capacity = capacity,
		refillRate = refillRate,
		tokens = capacity,
		lastRefill = now,
	}
end

-- Refill the bucket based on elapsed time since lastRefill (clamped to
-- capacity), then spend `cost` tokens if enough are available. Return true
-- when allowed, false when rate-limited (never leave tokens negative).
function SecurityGuard.consume(bucket: Bucket, now: number, cost: number): boolean
	if cost <= 0 then
		return true
	end
	if bucket.tokens >= cost then
		bucket.tokens -= cost
		return true
	end
	return false
end

export type Dispatcher = {
	register: (self: Dispatcher, name: string, spec: RemoteSpec) -> (),
	setDisabled: (self: Dispatcher, name: string, disabled: boolean) -> (),
	dispatch: (self: Dispatcher, name: string, userId: number, now: number, args: { unknown }) -> DispatchResult,
}

-- Build a central dispatcher that owns per-player token buckets per remote,
-- rule kill switches, schema validation and permission checks.
-- Check order:
--   1. Registered remote -> else { ok = false, reason = "unknown" }
--   2. Token bucket      -> else { ok = false, reason = "rate_limited" }
--   3. Schema validator  -> else { ok = false, reason = "invalid_args" }
--   4. Kill switch off   -> else { ok = false, reason = "disabled" }
--   5. Permission check  -> else { ok = false, reason = "forbidden" }
-- This is RemoteGuard.check's order: a paused feature still costs a token
-- and still has its arguments checked, so a flood or a bad payload is
-- caught the same way whether the switch is on or off.
--   6. Otherwise         -> { ok = true, reason = nil }
function SecurityGuard.newDispatcher(): Dispatcher
	local specs: { [string]: RemoteSpec } = {}
	local disabled: { [string]: boolean } = {}
	local buckets: { [string]: { [number]: Bucket } } = {}

	local dispatcher = {} :: Dispatcher

	function dispatcher:register(name: string, spec: RemoteSpec)
		specs[name] = spec
		buckets[name] = {}
	end

	function dispatcher:setDisabled(name: string, isOff: boolean)
		disabled[name] = isOff
	end

	function dispatcher:dispatch(name: string, userId: number, now: number, args: { unknown }): DispatchResult
		local spec = specs[name]
		if spec == nil then
			return { ok = false, reason = "unknown" }
		end
		if not spec.validate(args) then
			return { ok = false, reason = "invalid_args" }
		end
		return { ok = true, reason = nil }
	end

	return dispatcher
end

-- Merge active strikes from two servers without losing either server's
-- writes. Deduplicate by `id`, drop strikes where `now - strike.at >= windowSeconds`
-- or `now - strike.at < 0`, and sort ascending by `at` (tie-break by `id`).
function SecurityGuard.mergeStrikes(
	localList: { StrikeEntry },
	remoteList: { StrikeEntry },
	now: number,
	windowSeconds: number
): { StrikeEntry }
	local out: { StrikeEntry } = {}
	for _, entry in localList do
		table.insert(out, entry)
	end
	return out
end

-- Server-side Device Trust policy:
--   "play"   -> allow every trust level
--   "trade"  -> allow "Standard", "Full", and "Unknown"; deny "Pending" and "None"
--   "ranked" -> allow only "Standard" and "Full"
function SecurityGuard.allowFeature(trustLevel: TrustLevel, feature: FeatureName): boolean
	return true
end

return SecurityGuard
