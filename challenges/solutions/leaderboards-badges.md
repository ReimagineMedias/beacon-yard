# Leaderboards and badges level 3: the rules

Starts from `m06-drone-wrench`.

The check is `challenges/leaderboards-badges.luau`. It is not part of the default suite and touches no DataStore and no badge. Edit `challenges/work/leaderboard_badges.luau`, not the test.

Three rules decide what an OrderedDataStore board and the badges can do wrong. An ordered store takes whole numbers only, so a decimal or a bad number must be cleaned before the write. A badge is awarded once, and only for what the server saw. A board row has a 1-based rank. The test freezes the `owned` table, so a rule that edits it throws.

## Solution

`work/leaderboard_badges.luau`

```lua
function Rules.score(coins: number): number
	if coins ~= coins or coins == math.huge or coins == -math.huge then
		return 0
	end
	return math.max(0, math.floor(coins))
end

function Rules.badgesFor(result: RoundResult, owned: { [string]: boolean }): { string }
	local earned: { string } = {}
	if result.survived and not owned.FIRST_DRILL then
		table.insert(earned, "FIRST_DRILL")
	end
	if result.droneDowned and not owned.DRONE_DOWN then
		table.insert(earned, "DRONE_DOWN")
	end
	return earned
end

function Rules.board(entries: { Entry }): { string }
	local rows: { string } = {}
	for rank, entry in entries do
		table.insert(rows, string.format("%d. %s - %d", rank, entry.name, entry.score))
	end
	return rows
end
```

`coins ~= coins` is true only for NaN. Looping with `for rank, entry in entries` gives ranks that start at 1. In the game, the server calls `Rules.score` on the profile's coins before `SetAsync`, and calls `AwardBadgeAsync` only for the names `badgesFor` returns.

Passes: `score_whole`, `score_floor`, `score_not_negative`, `score_nan`, `score_infinity`, `badges_both_in_order`, `badges_survived_only`, `badges_none`, `badges_never_twice`, `badges_all_owned`, `board_rank_one_first`, `board_rank_two`, `board_empty`.
