# Designing for groups level 3: the two-lever repair and the crew goal

Starts from `m14-ship`.

The check is `challenges/designing-for-groups.luau`. It is not part of the default suite and needs no second client. Edit `challenges/work/coop_rules.luau`, not the test.

The rules: the repair shows only with at least 2 players; one player can hold one lever at a time; the repair finishes only when two different players who are still in the server pull within 1.5 seconds of each other, and the later pull is at most 1.5 seconds old. A crew goal counts each player for at most half of the goal and never goes past it.

## Solution

`work/coop_rules.luau`

```lua
function Coop.available(playerCount: number): boolean
	return playerCount >= Coop.MIN_PLAYERS
end

function Coop.pull(levers: Levers, lever: string, userId: number, now: number): Levers
	if lever ~= "left" and lever ~= "right" then
		return levers
	end
	local nextLevers: Levers = { left = levers.left, right = levers.right }
	local pulled: Pull = { userId = userId, at = now }
	if lever == "left" then
		nextLevers.left = pulled
		if nextLevers.right and nextLevers.right.userId == userId then
			nextLevers.right = nil
		end
	else
		nextLevers.right = pulled
		if nextLevers.left and nextLevers.left.userId == userId then
			nextLevers.left = nil
		end
	end
	return nextLevers
end

function Coop.isRepaired(levers: Levers, now: number, present: { [number]: boolean }): boolean
	local left, right = levers.left, levers.right
	if left == nil or right == nil then
		return false
	end
	if left.userId == right.userId then
		return false
	end
	if present[left.userId] ~= true or present[right.userId] ~= true then
		return false
	end
	if math.abs(left.at - right.at) > Coop.WINDOW_SECONDS then
		return false
	end
	return now - math.max(left.at, right.at) <= Coop.WINDOW_SECONDS
end

function Coop.crewProgress(contributions: { [number]: number }, goal: number): number
	local cap = goal * Coop.MAX_SHARE
	local total = 0
	for _, amount in contributions do
		total += math.clamp(amount, 0, cap)
	end
	return math.min(total, goal)
end

```

`pull` copies the table before changing it, so the server can keep the old state for logging and the test can check that nothing leaked. Letting go of the other lever is what stops one player from standing between the levers and pulling both: the rule says "two people", so the code must too. `isRepaired` checks the userIds and the present set as well as the times, because a player who leaves after pulling must not finish a job for the one who stayed. `math.clamp(amount, 0, cap)` handles both the negative amount and the one-player cap in one line.

Passes: `solo_hidden`, `empty_hidden`, `pair_shown`, `crowd_shown`, `pull_sets_lever`, `pull_is_new_table`, `unknown_lever_ignored`, `two_players_repair`, `one_player_lets_go`, `one_player_never_repairs`, `same_user_rejected`, `pulls_too_far_apart`, `window_inclusive`, `stale_pair`, `left_player_gone`, `stranger_absent`, `crew_sums`, `crew_caps_one_player`, `crew_caps_goal`, `crew_ignores_negative`, `crew_empty`.
