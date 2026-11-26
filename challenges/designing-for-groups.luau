--!strict

-- Starts from m14-ship.
-- Level 3 check for the designing-for-groups lesson: the two-lever beacon
-- repair finishes only with two different players pulling within the
-- window, and a crew goal caps what one player can add. Pure logic, so it
-- runs without a second client. Not part of the default suite.

type Pull = { userId: number, at: number }
type Levers = { left: Pull?, right: Pull? }

local Coop = require(script.Parent:WaitForChild("work"):WaitForChild("coop_rules")) :: {
	MIN_PLAYERS: number,
	WINDOW_SECONDS: number,
	MAX_SHARE: number,
	available: (playerCount: number) -> boolean,
	pull: (levers: Levers, lever: string, userId: number, now: number) -> Levers,
	isRepaired: (levers: Levers, now: number, present: { [number]: boolean }) -> boolean,
	crewProgress: (contributions: { [number]: number }, goal: number) -> number,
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

local A, B, C = 101, 202, 303
local BOTH = { [A] = true, [B] = true }

local function run(ctx: ChallengeCtx?)
	expect(ctx, "solo_hidden", Coop.available(1) == false, "one player alone must never see the repair")
	expect(ctx, "empty_hidden", Coop.available(0) == false, "an empty server shows nothing")
	expect(ctx, "pair_shown", Coop.available(2) == true, "two players can do the repair")
	expect(ctx, "crowd_shown", Coop.available(8) == true, "a full yard can do the repair")

	local empty: Levers = {}
	local one = Coop.pull(empty, "left", A, 10)
	expect(
		ctx,
		"pull_sets_lever",
		one.left ~= nil and one.left.userId == A and one.left.at == 10,
		"left is held by A at 10"
	)
	expect(ctx, "pull_is_new_table", empty.left == nil, "pull must not change the table it was given")
	local same = Coop.pull(one, "middle", B, 11)
	expect(
		ctx,
		"unknown_lever_ignored",
		same.left ~= nil and same.left.userId == A and same.right == nil,
		"an unknown lever name changes nothing"
	)

	local two = Coop.pull(one, "right", B, 11)
	expect(ctx, "two_players_repair", Coop.isRepaired(two, 11.2, BOTH) == true, "A at 10 and B at 11 is 1 s apart")

	local solo = Coop.pull(one, "right", A, 10.5)
	expect(ctx, "one_player_lets_go", solo.left == nil, "A cannot hold left while pulling right")
	expect(
		ctx,
		"one_player_never_repairs",
		Coop.isRepaired(solo, 10.6, BOTH) == false,
		"one player cannot repair alone"
	)
	local forged: Levers = { left = { userId = A, at = 10 }, right = { userId = A, at = 10.2 } }
	expect(ctx, "same_user_rejected", Coop.isRepaired(forged, 10.3, BOTH) == false, "both levers by the same userId")

	local late = Coop.pull(one, "right", B, 12)
	expect(
		ctx,
		"pulls_too_far_apart",
		Coop.isRepaired(late, 12, BOTH) == false,
		"pulls 2 s apart miss the 1.5 s window"
	)
	local edge = Coop.pull(one, "right", B, 11.5)
	expect(ctx, "window_inclusive", Coop.isRepaired(edge, 11.5, BOTH) == true, "exactly 1.5 s apart still counts")
	expect(ctx, "stale_pair", Coop.isRepaired(two, 13, BOTH) == false, "the later pull at 11 is 2 s old at 13")

	expect(
		ctx,
		"left_player_gone",
		Coop.isRepaired(two, 11.2, { [A] = true }) == false,
		"B left the server, so the repair must not finish"
	)
	expect(
		ctx,
		"stranger_absent",
		Coop.isRepaired(two, 11.2, { [A] = true, [C] = true }) == false,
		"present must contain both pullers"
	)

	local even = Coop.crewProgress({ [A] = 30, [B] = 40 }, 100)
	expect(ctx, "crew_sums", even == 70, "30 + 40 is 70, got " .. tostring(even))
	local carry = Coop.crewProgress({ [A] = 90, [B] = 5 }, 100)
	expect(
		ctx,
		"crew_caps_one_player",
		carry == 55,
		"A counts for at most 50 of 100, plus B's 5, got " .. tostring(carry)
	)
	local over = Coop.crewProgress({ [A] = 60, [B] = 60, [C] = 60 }, 100)
	expect(ctx, "crew_caps_goal", over == 100, "the total never passes the goal, got " .. tostring(over))
	local negative = Coop.crewProgress({ [A] = -20, [B] = 10 }, 100)
	expect(ctx, "crew_ignores_negative", negative == 10, "a negative amount counts as 0, got " .. tostring(negative))
	expect(ctx, "crew_empty", Coop.crewProgress({}, 100) == 0, "no contributions is 0")
end

return {
	name = "designing-for-groups",
	milestone = "m14-ship",
	run = run,
}
