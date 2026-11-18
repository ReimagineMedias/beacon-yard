--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for the leaderboards and badges chapter: the scoring and
-- award rules as pure functions, so no DataStore or badge is touched. Not
-- part of the default suite.

type RoundResult = {
	survived: boolean,
	droneDowned: boolean,
}

type Entry = {
	name: string,
	score: number,
}

local Rules = require(script.Parent:WaitForChild("work"):WaitForChild("leaderboard_badges")) :: {
	score: (coins: number) -> number,
	badgesFor: (result: RoundResult, owned: { [string]: boolean }) -> { string },
	board: (entries: { Entry }) -> { string },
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

local function list(items: { string }): string
	return "{" .. table.concat(items, ",") .. "}"
end

return {
	name = "leaderboards-badges",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		expect(ctx, "score_whole", Rules.score(155) == 155, "155 coins score 155, got " .. tostring(Rules.score(155)))
		expect(
			ctx,
			"score_floor",
			Rules.score(155.9) == 155,
			"155.9 rounds down to 155, got " .. tostring(Rules.score(155.9))
		)
		expect(
			ctx,
			"score_not_negative",
			Rules.score(-20) == 0,
			"a negative balance scores 0, got " .. tostring(Rules.score(-20))
		)
		expect(ctx, "score_nan", Rules.score(0 / 0) == 0, "NaN scores 0, got " .. tostring(Rules.score(0 / 0)))
		expect(
			ctx,
			"score_infinity",
			Rules.score(math.huge) == 0,
			"infinity scores 0, got " .. tostring(Rules.score(math.huge))
		)

		local both = Rules.badgesFor({ survived = true, droneDowned = true }, {})
		expect(ctx, "badges_both_in_order", list(both) == "{FIRST_DRILL,DRONE_DOWN}", "got " .. list(both))

		local survivedOnly = Rules.badgesFor({ survived = true, droneDowned = false }, {})
		expect(ctx, "badges_survived_only", list(survivedOnly) == "{FIRST_DRILL}", "got " .. list(survivedOnly))

		local none = Rules.badgesFor({ survived = false, droneDowned = false }, {})
		expect(ctx, "badges_none", #none == 0, "a round with no achievement earns nothing, got " .. list(none))

		local repeated = Rules.badgesFor({ survived = true, droneDowned = true }, { FIRST_DRILL = true })
		expect(
			ctx,
			"badges_never_twice",
			list(repeated) == "{DRONE_DOWN}",
			"an owned badge is left out, got " .. list(repeated)
		)

		-- Frozen: a rule that edits the owned table throws.
		local owned = table.freeze({ FIRST_DRILL = true, DRONE_DOWN = true })
		local all = Rules.badgesFor({ survived = true, droneDowned = true }, owned)
		expect(ctx, "badges_all_owned", #all == 0, "nothing new to award, got " .. list(all))

		local rows = Rules.board({ { name = "Mira", score = 155 }, { name = "Jun", score = 90 } })
		expect(ctx, "board_rank_one_first", rows[1] == "1. Mira - 155", "got " .. tostring(rows[1]))
		expect(ctx, "board_rank_two", rows[2] == "2. Jun - 90", "got " .. tostring(rows[2]))
		expect(ctx, "board_empty", #Rules.board({}) == 0, "no entries, no rows")
	end,
}
