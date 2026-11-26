# Solution: security-at-scale

Starts from `m14-ship`. Edit `challenges/work/security_guard.luau`, then run `game.ServerScriptService.RunGameTests:Invoke("security-at-scale", "security-at-scale-guard")` in the server command bar.

## Complete `challenges/work/security_guard.luau`

```luau
--!strict
--# selene: allow(unused_variable)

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

function SecurityGuard.newBucket(capacity: number, refillRate: number, now: number): Bucket
	return {
		capacity = capacity,
		refillRate = refillRate,
		tokens = capacity,
		lastRefill = now,
	}
end

function SecurityGuard.consume(bucket: Bucket, now: number, cost: number): boolean
	if now > bucket.lastRefill then
		local elapsed = now - bucket.lastRefill
		bucket.tokens = math.min(bucket.capacity, bucket.tokens + elapsed * bucket.refillRate)
		bucket.lastRefill = now
	end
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
		local perRemote = buckets[name]
		local bucket = perRemote[userId]
		if bucket == nil then
			bucket = SecurityGuard.newBucket(spec.capacity, spec.refillRate, now)
			perRemote[userId] = bucket
		end
		if not SecurityGuard.consume(bucket, now, 1) then
			return { ok = false, reason = "rate_limited" }
		end
		if not spec.validate(args) then
			return { ok = false, reason = "invalid_args" }
		end
		if disabled[name] == true then
			return { ok = false, reason = "disabled" }
		end
		if spec.authorize ~= nil and not spec.authorize(userId, args) then
			return { ok = false, reason = "forbidden" }
		end
		return { ok = true, reason = nil }
	end

	return dispatcher
end

function SecurityGuard.mergeStrikes(
	localList: { StrikeEntry },
	remoteList: { StrikeEntry },
	now: number,
	windowSeconds: number
): { StrikeEntry }
	local seen: { [string]: boolean } = {}
	local out: { StrikeEntry } = {}

	local function addList(list: { StrikeEntry })
		for _, entry in list do
			local age = now - entry.at
			if age >= 0 and age < windowSeconds and not seen[entry.id] then
				seen[entry.id] = true
				table.insert(out, entry)
			end
		end
	end

	addList(localList)
	addList(remoteList)

	table.sort(out, function(a: StrikeEntry, b: StrikeEntry): boolean
		if a.at ~= b.at then
			return a.at < b.at
		end
		return a.id < b.id
	end)

	return out
end

function SecurityGuard.allowFeature(trustLevel: TrustLevel, feature: FeatureName): boolean
	if feature == "play" then
		return true
	end
	if feature == "trade" then
		return trustLevel == "Unknown" or trustLevel == "Standard" or trustLevel == "Full"
	end
	if feature == "ranked" then
		return trustLevel == "Standard" or trustLevel == "Full"
	end
	return false
end

return SecurityGuard
```

## Why each check works

- `consume` computes elapsed time since `lastRefill`, clamps `tokens` at `capacity` so an idle player cannot build an infinite burst, and refuses calls that would drop `tokens` below 0.
- `dispatch` checks unknown remotes, then the token bucket, then the arguments, then the kill switch, then permission. That is `RemoteGuard.check`'s order in the game. The bucket runs first, so spam fails cheaply. The switch runs after the bucket and the schema, so a paused feature is still rate-limited and still rejects a bad payload, and one Experience Config flip still stops the handler from running.
- `mergeStrikes` unions strikes by `id` inside `[0, windowSeconds)` and sorts them deterministically, so two servers writing through `UpdateAsync` never overwrite each other's evidence.
- `allowFeature` keeps `"play"` open to everyone, treats `"Pending"` and `"None"` as untrusted for `"trade"`, and restricts `"ranked"` to verified `"Standard"` and `"Full"` devices.
