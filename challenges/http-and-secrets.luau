--!strict

-- Starts from m14-ship.
-- Level 3 check for the HttpService and Secrets lesson: the pure rules of a
-- round-summary outbox. It sends nothing, so it needs no secret, no
-- backend and no Allow HTTP Requests setting.
-- Not part of the default suite. Run it with
-- RunGameTests:Invoke("http-and-secrets") (see challenges/README.md).
-- It reads only work/backend_outbox.luau.
-- The UserIds below are made-up small numbers, not real accounts.

type PlayerInfo = {
	UserId: number,
	Name: string,
}

type Round = {
	id: string,
	endedAt: number,
	roundSeconds: number,
	players: { PlayerInfo },
}

local Outbox = require(script.Parent:WaitForChild("work"):WaitForChild("backend_outbox")) :: {
	shouldRetry: (status: number?) -> boolean,
	backoff: (attempt: number, baseSeconds: number, capSeconds: number) -> number,
	push: (queue: { string }, item: string, maxSize: number) -> number,
	underLimit: (sentAt: { number }, now: number, limit: number, windowSeconds: number) -> boolean,
	summary: (round: Round) -> { [string]: unknown },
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

local function retryRow(codes: { number }, wanted: boolean): (boolean, string)
	for _, code in codes do
		if Outbox.shouldRetry(code) ~= wanted then
			return false, tostring(code)
		end
	end
	return true, ""
end

local function times(count: number, now: number, age: number): { number }
	local list = {}
	for _ = 1, count do
		table.insert(list, now - age)
	end
	return list
end

local function run(ctx: ChallengeCtx?)
	local retryOk, retryBad = retryRow({ 408, 429, 500, 502, 503, 599 }, true)
	expect(ctx, "retry_transient", retryOk, "408, 429 and 5xx are worth another try, wrong for " .. retryBad)
	local stopOk, stopBad = retryRow({ 200, 204, 400, 401, 403, 404, 413 }, false)
	expect(ctx, "retry_final", stopOk, "2xx worked and other 4xx will fail the same way again, wrong for " .. stopBad)
	expect(ctx, "retry_thrown", Outbox.shouldRetry(nil), "a request that threw (nil status) is retried")

	local waits = {}
	for attempt = 1, 4 do
		table.insert(waits, Outbox.backoff(attempt, 2, 60))
	end
	expect(
		ctx,
		"backoff_doubles",
		waits[1] == 2 and waits[2] == 4 and waits[3] == 8 and waits[4] == 16,
		"attempts 1 to 4 wait 2, 4, 8, 16 seconds, got " .. table.concat(waits, ", ")
	)
	expect(ctx, "backoff_cap", Outbox.backoff(6, 2, 60) == 60, "attempt 6 would be 64 seconds, capped at 60")
	expect(ctx, "backoff_floor", Outbox.backoff(0, 2, 60) == 2, "an attempt below 1 counts as 1")

	local queue = { "a", "b", "c" }
	local dropped = Outbox.push(queue, "d", 3)
	expect(
		ctx,
		"push_drops_oldest",
		dropped == 1 and #queue == 3 and queue[1] == "b" and queue[3] == "d",
		"a full queue of 3 drops a and keeps b, c, d, got " .. table.concat(queue, ", ")
	)
	local roomy = { "a" }
	expect(
		ctx,
		"push_keeps_when_room",
		Outbox.push(roomy, "b", 3) == 0 and #roomy == 2 and roomy[2] == "b",
		"with room left nothing is dropped and the item goes last"
	)
	local tiny = { "a", "b", "c", "d" }
	expect(
		ctx,
		"push_shrinks",
		Outbox.push(tiny, "e", 2) == 3 and #tiny == 2 and tiny[1] == "d" and tiny[2] == "e",
		"pushing into an over-full queue drops until it fits"
	)

	local now = 1000
	expect(
		ctx,
		"limit_below",
		Outbox.underLimit(times(499, now, 10), now, 500, 60),
		"499 requests in the last minute leave room for one more"
	)
	expect(
		ctx,
		"limit_reached",
		not Outbox.underLimit(times(500, now, 10), now, 500, 60),
		"500 requests in the last minute reach the limit"
	)
	expect(
		ctx,
		"limit_old_ignored",
		Outbox.underLimit(times(500, now, 60), now, 500, 60),
		"requests exactly 60 seconds old are outside the window"
	)

	local body = Outbox.summary({
		id = "round-7",
		endedAt = 1700,
		roundSeconds = 40,
		players = {
			{ UserId = 101, Name = "YardTester1" },
			{ UserId = 102, Name = "YardTester2" },
			{ UserId = 103, Name = "YardTester3" },
		},
	})
	expect(
		ctx,
		"summary_fields",
		body.id == "round-7" and body.endedAt == 1700 and body.roundSeconds == 40 and body.playerCount == 3,
		"the summary keeps id, endedAt, roundSeconds and playerCount = 3"
	)
	local extra = {}
	for key, value in body do
		if key ~= "id" and key ~= "endedAt" and key ~= "roundSeconds" and key ~= "playerCount" then
			table.insert(extra, tostring(key))
		end
		if value == 101 or value == "YardTester1" or type(value) == "table" then
			table.insert(extra, tostring(key) .. " (player data)")
		end
	end
	expect(
		ctx,
		"summary_no_player_data",
		#extra == 0,
		"the summary must hold nothing else, found " .. table.concat(extra, ", ")
	)

	print("TEST SUITE DONE")
end

return {
	name = "http-and-secrets",
	milestone = "m14-ship",
	run = run,
}
