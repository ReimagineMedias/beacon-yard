--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for the lobby and teleport chapter: the lobby's rules as pure
-- functions, so nothing teleports and no lobby place is needed. Not part of
-- the default suite.

local Teleport = require(script.Parent:WaitForChild("work"):WaitForChild("teleport_data")) :: {
	matchId: (data: unknown) -> string?,
	batches: (players: { number }, size: number?) -> { { number } },
	shouldRetry: (resultName: string) -> boolean,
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

local function ids(count: number): { number }
	local out: { number } = {}
	for i = 1, count do
		table.insert(out, 1000 + i)
	end
	return out
end

local function sizes(groups: { { number } }): string
	local parts: { string } = {}
	for _, group in groups do
		table.insert(parts, tostring(#group))
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

return {
	name = "lobby-and-teleport",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		local guid = "7f3c2a90-1b4e-4d6a-9c1f-0a2b3c4d5e6f"
		expect(ctx, "match_id_valid", Teleport.matchId({ matchId = guid }) == guid, "a valid id is returned")
		expect(ctx, "match_id_nil_data", Teleport.matchId(nil) == nil, "nil data has no match id")
		expect(ctx, "match_id_not_table", Teleport.matchId("7f3c") == nil, "a string is not teleport data")
		expect(ctx, "match_id_missing", Teleport.matchId({ size = 4 }) == nil, "data without a matchId has none")
		expect(ctx, "match_id_not_string", Teleport.matchId({ matchId = 12345 }) == nil, "a number is not a match id")
		expect(ctx, "match_id_empty", Teleport.matchId({ matchId = "" }) == nil, "an empty id is not valid")
		expect(
			ctx,
			"match_id_bad_characters",
			Teleport.matchId({ matchId = "x; DROP" }) == nil,
			"spaces and symbols are rejected"
		)
		expect(
			ctx,
			"match_id_too_long",
			Teleport.matchId({ matchId = string.rep("a", 65) }) == nil,
			"65 characters is too long"
		)
		expect(
			ctx,
			"match_id_longest",
			Teleport.matchId({ matchId = string.rep("a", 64) }) ~= nil,
			"64 characters is allowed"
		)

		local fifty = Teleport.batches(ids(50))
		expect(ctx, "batch_fifty_is_one", sizes(fifty) == "{50}", "50 players are one call, got " .. sizes(fifty))

		local seventyTwo = Teleport.batches(ids(72))
		expect(
			ctx,
			"batch_seventy_two",
			sizes(seventyTwo) == "{50,22}",
			"72 players are 50 and 22, got " .. sizes(seventyTwo)
		)

		local hundredOne = Teleport.batches(ids(101))
		expect(
			ctx,
			"batch_hundred_one",
			sizes(hundredOne) == "{50,50,1}",
			"101 players are 50, 50 and 1, got " .. sizes(hundredOne)
		)

		local custom = Teleport.batches(ids(5), 2)
		expect(ctx, "batch_custom_size", sizes(custom) == "{2,2,1}", "size 2 gives 2, 2 and 1, got " .. sizes(custom))

		local none = Teleport.batches({})
		expect(ctx, "batch_empty", #none == 0, "no players, no calls, got " .. sizes(none))

		local order = Teleport.batches(ids(60))
		local first, second = order[1], order[2]
		expect(
			ctx,
			"batch_keeps_order",
			first ~= nil and second ~= nil and first[1] == 1001 and second[1] == 1051,
			"batches keep the join order"
		)

		local source = table.freeze(ids(3))
		local copy = Teleport.batches(source, 2)
		expect(ctx, "batch_leaves_input", #source == 3 and #copy == 2, "the caller's list is not changed")

		expect(ctx, "retry_failure", Teleport.shouldRetry("Failure") == true, "Failure is worth a retry")
		expect(ctx, "retry_flooded", Teleport.shouldRetry("Flooded") == true, "Flooded is worth a retry after a wait")
		expect(
			ctx,
			"no_retry_invalid",
			Teleport.shouldRetry("Unauthorized") == false,
			"Unauthorized will not fix itself"
		)
		expect(
			ctx,
			"no_retry_game_full",
			Teleport.shouldRetry("GameFull") == false,
			"GameFull is reported, not retried"
		)
		expect(
			ctx,
			"no_retry_unknown",
			Teleport.shouldRetry("SomethingNew") == false,
			"an unknown result is not retried"
		)
	end,
}
