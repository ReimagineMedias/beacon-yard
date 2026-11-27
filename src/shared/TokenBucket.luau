--!strict

-- A token bucket is a simple rate limit. The bucket holds tokens, and every
-- action costs one. Tokens come back slowly over time, up to a maximum.
-- A player who acts in short bursts is fine, because the bucket is full.
-- A player who spams runs the bucket dry and gets told no.
--
-- The bucket never reads the clock. You pass the time in, so the same code
-- runs in a server script and in a test. A clock that jumps backwards
-- refills nothing. A keyed bucket keeps one bucket per key, such as a
-- player, and a new key starts full.

export type Bucket = {
	take: (self: Bucket, now: number, cost: number?) -> boolean,
}

export type Keyed<K> = {
	take: (self: Keyed<K>, key: K, now: number, cost: number?) -> boolean,
	forget: (self: Keyed<K>, key: K) -> (),
	count: (self: Keyed<K>) -> number,
}

local TokenBucket = {}

function TokenBucket.new(capacity: number, refillPerSecond: number, now: number): Bucket
	local tokens = capacity
	local last = now

	local bucket = {} :: Bucket
	function bucket.take(_self: Bucket, at: number, cost: number?): boolean
		local elapsed = math.max(0, at - last)
		last = math.max(last, at)
		tokens = math.min(capacity, tokens + elapsed * refillPerSecond)
		local price = cost or 1
		if tokens >= price then
			tokens -= price
			return true
		end
		return false
	end
	return bucket
end

function TokenBucket.keyed<K>(capacity: number, refillPerSecond: number): Keyed<K>
	local buckets: { [K]: Bucket } = {}
	local size = 0

	local keyed = {} :: Keyed<K>
	function keyed.take(_self: Keyed<K>, key: K, now: number, cost: number?): boolean
		local bucket = buckets[key]
		if bucket == nil then
			bucket = TokenBucket.new(capacity, refillPerSecond, now)
			buckets[key] = bucket
			size += 1
		end
		return bucket:take(now, cost)
	end
	function keyed.forget(_self: Keyed<K>, key: K)
		if buckets[key] ~= nil then
			buckets[key] = nil
			size -= 1
		end
	end
	function keyed.count(_self: Keyed<K>): number
		return size
	end
	return keyed
end

return TokenBucket
