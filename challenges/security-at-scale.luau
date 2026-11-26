--!strict

-- Starts from m14-ship.
-- Level 3 check for the security-at-scale lesson: token bucket rate limiting,
-- one remote validation wrapper, cross-server strike merging and Device Trust gating.
-- Pure Luau: reads challenges/work/security_guard.luau only.

type Bucket = {
	capacity: number,
	refillRate: number,
	tokens: number,
	lastRefill: number,
}

type RemoteSpec = {
	capacity: number,
	refillRate: number,
	validate: (args: { unknown }) -> boolean,
	authorize: ((userId: number, args: { unknown }) -> boolean)?,
}

type DispatchResult = {
	ok: boolean,
	reason: string?,
}

type Dispatcher = {
	register: (self: Dispatcher, name: string, spec: RemoteSpec) -> (),
	setDisabled: (self: Dispatcher, name: string, disabled: boolean) -> (),
	dispatch: (self: Dispatcher, name: string, userId: number, now: number, args: { unknown }) -> DispatchResult,
}

type StrikeEntry = {
	id: string,
	kind: string,
	weight: number,
	at: number,
}

type GuardApi = {
	newBucket: (capacity: number, refillRate: number, now: number) -> Bucket,
	consume: (bucket: Bucket, now: number, cost: number) -> boolean,
	newDispatcher: () -> Dispatcher,
	mergeStrikes: (
		localList: { StrikeEntry },
		remoteList: { StrikeEntry },
		now: number,
		windowSeconds: number
	) -> { StrikeEntry },
	allowFeature: (trustLevel: string, feature: string) -> boolean,
}

local Guard = require(script.Parent:WaitForChild("work"):WaitForChild("security_guard")) :: GuardApi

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

local function run(ctx: ChallengeCtx?)
	-- 1. Token bucket: allows burst up to capacity, blocks overflow, refills over time and clamps.
	local b = Guard.newBucket(3, 1, 10)
	local burstOk = Guard.consume(b, 10, 1) and Guard.consume(b, 10, 1) and Guard.consume(b, 10, 1)
	expect(ctx, "bucket_burst", burstOk, "a fresh bucket with capacity 3 should allow 3 quick calls")
	expect(
		ctx,
		"bucket_empty_reject",
		not Guard.consume(b, 10.2, 1) and b.tokens >= 0,
		"a 4th call at 0.2 s (0.2 tokens) should be rejected without going negative"
	)
	expect(
		ctx,
		"bucket_refill",
		Guard.consume(b, 11.0, 1),
		"after 1 full second at rate 1/s the bucket should refill 1 token and allow a call"
	)
	-- Waiting a long time should clamp tokens to capacity, not stockpile infinity.
	local afterIdle = Guard.consume(b, 200, 1)
		and Guard.consume(b, 200, 1)
		and Guard.consume(b, 200, 1)
		and not Guard.consume(b, 200, 1)
	expect(ctx, "bucket_clamp", afterIdle, "idle refill must clamp at capacity (3), not accumulate past it")

	-- 2. Remote dispatcher: unknown, rate limit, schema, kill switch, permission, per-player isolation.
	local d = Guard.newDispatcher()
	d:register("ShopBuy", {
		capacity = 2,
		refillRate = 0.5,
		validate = function(args: { unknown }): boolean
			local item = args[1]
			return item == "Speed" or item == "Shield"
		end,
		authorize = function(userId: number): boolean
			return userId ~= 999
		end,
	})

	local rUnknown = d:dispatch("GiveCoins", 101, 1, {})
	expect(
		ctx,
		"dispatch_unknown",
		not rUnknown.ok and rUnknown.reason == "unknown",
		"unregistered remote should fail with reason 'unknown'"
	)

	local rOk1 = d:dispatch("ShopBuy", 101, 1, { "Speed" })
	local rOk2 = d:dispatch("ShopBuy", 101, 1.1, { "Shield" })
	local rBurst = d:dispatch("ShopBuy", 101, 1.2, { "Speed" })
	expect(
		ctx,
		"dispatch_rate_limit",
		rOk1.ok and rOk2.ok and not rBurst.ok and rBurst.reason == "rate_limited",
		"capacity 2 should allow 2 fast calls and reject the 3rd with 'rate_limited'"
	)

	-- Another player has their own bucket.
	local rOther = d:dispatch("ShopBuy", 202, 1.2, { "Speed" })
	expect(ctx, "dispatch_per_player", rOther.ok, "player 202 should have a separate token bucket from player 101")

	-- Bad schema rejected with invalid_args.
	local rBad = d:dispatch("ShopBuy", 303, 5, { "FreeAdmin" })
	expect(
		ctx,
		"dispatch_schema",
		not rBad.ok and rBad.reason == "invalid_args",
		"bad item name should fail with reason 'invalid_args'"
	)

	-- Permission check rejected with forbidden.
	local rForb = d:dispatch("ShopBuy", 999, 5, { "Speed" })
	expect(
		ctx,
		"dispatch_forbidden",
		not rForb.ok and rForb.reason == "forbidden",
		"unauthorized user should fail with reason 'forbidden'"
	)

	-- Kill switch: checked after the bucket and the schema, as RemoteGuard.check does.
	d:setDisabled("ShopBuy", true)
	local rOffBad = d:dispatch("ShopBuy", 404, 10, { "FreeAdmin" })
	local rOff = d:dispatch("ShopBuy", 202, 10, { "Speed" })
	expect(
		ctx,
		"dispatch_disabled",
		not rOffBad.ok and rOffBad.reason == "invalid_args" and not rOff.ok and rOff.reason == "disabled",
		"a disabled remote should still reject bad arguments with 'invalid_args' first, then fail valid calls with 'disabled'"
	)
	d:setDisabled("ShopBuy", false)
	expect(ctx, "dispatch_reenabled", d:dispatch("ShopBuy", 202, 10, { "Speed" }).ok, "re-enabling should pass again")

	-- 3. Cross-server strike merge: union, dedupe by id, prune expired, sort ascending by at.
	local serverA: { StrikeEntry } = {
		{ id = "s1", kind = "speed", weight = 1, at = 400 }, -- expired at now=1000 with window 600
		{ id = "s2", kind = "teleport", weight = 3, at = 820 },
		{ id = "s3", kind = "swing_origin", weight = 2, at = 900 },
	}
	local serverB: { StrikeEntry } = {
		{ id = "s2", kind = "teleport", weight = 3, at = 820 }, -- duplicate across servers
		{ id = "s4", kind = "speed", weight = 1, at = 750 },
		{ id = "s5", kind = "speed", weight = 1, at = 1050 }, -- future timestamp, drop
	}
	local merged = Guard.mergeStrikes(serverA, serverB, 1000, 600)
	local mergeOk = #merged == 3 and merged[1].id == "s4" and merged[2].id == "s2" and merged[3].id == "s3"
	expect(
		ctx,
		"strikes_merge",
		mergeOk,
		"expected 3 unique in-window strikes ordered s4 (750), s2 (820), s3 (900), got count=" .. tostring(#merged)
	)

	-- 4. Device Trust policy: play allows all; trade allows Unknown/Standard/Full; ranked allows Standard/Full.
	expect(
		ctx,
		"trust_play",
		Guard.allowFeature("Pending", "play")
			and Guard.allowFeature("None", "play")
			and Guard.allowFeature("Unknown", "play")
			and Guard.allowFeature("Standard", "play")
			and Guard.allowFeature("Full", "play"),
		"play should allow every trust level"
	)
	expect(
		ctx,
		"trust_trade",
		not Guard.allowFeature("Pending", "trade")
			and not Guard.allowFeature("None", "trade")
			and Guard.allowFeature("Unknown", "trade")
			and Guard.allowFeature("Standard", "trade")
			and Guard.allowFeature("Full", "trade"),
		"trade should deny Pending and None, and allow Unknown, Standard and Full"
	)
	expect(
		ctx,
		"trust_ranked",
		not Guard.allowFeature("Pending", "ranked")
			and not Guard.allowFeature("None", "ranked")
			and not Guard.allowFeature("Unknown", "ranked")
			and Guard.allowFeature("Standard", "ranked")
			and Guard.allowFeature("Full", "ranked"),
		"ranked should allow only Standard and Full"
	)

	print("TEST SUITE DONE")
end

return {
	name = "security-at-scale",
	milestone = "m14-ship",
	run = run,
}
