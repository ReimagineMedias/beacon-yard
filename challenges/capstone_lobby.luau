--!strict

-- Starts from m06-drone-wrench.
-- Not part of the default suite. Capstone project 7: the lobby queue.
-- The logic is pure, so it is graded before the lobby place exists.

local Lobby = require(script.Parent:WaitForChild("work"):WaitForChild("capstone_lobby")) :: {
	formMatches: (queue: { number }, size: number, minPlayers: number) -> ({ { number } }, { number }),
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

local function show(list: { number }): string
	local parts = {}
	for _, n in list do
		table.insert(parts, tostring(n))
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

local function showMatches(matches: { { number } }): string
	local parts = {}
	for _, m in matches do
		table.insert(parts, show(m))
	end
	return "[" .. table.concat(parts, " ") .. "]"
end

return {
	name = "capstone-lobby",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		local m1, r1 = Lobby.formMatches({ 1, 2, 3, 4, 5, 6, 7, 8 }, 4, 2)
		expect(
			ctx,
			"two_full",
			showMatches(m1) == "[{1,2,3,4} {5,6,7,8}]" and #r1 == 0,
			"8 players in 4s, got " .. showMatches(m1) .. " rest " .. show(r1)
		)

		local m2, r2 = Lobby.formMatches({ 1, 2, 3, 4, 5, 6 }, 4, 2)
		expect(
			ctx,
			"leftover_starts",
			showMatches(m2) == "[{1,2,3,4} {5,6}]" and #r2 == 0,
			"2 left over meets minPlayers 2, got " .. showMatches(m2) .. " rest " .. show(r2)
		)

		local m3, r3 = Lobby.formMatches({ 1, 2, 3, 4, 5 }, 4, 2)
		expect(
			ctx,
			"leftover_waits",
			showMatches(m3) == "[{1,2,3,4}]" and show(r3) == "{5}",
			"1 left over waits, got " .. showMatches(m3) .. " rest " .. show(r3)
		)

		local m4, r4 = Lobby.formMatches({ 7, 7, 8 }, 4, 2)
		expect(
			ctx,
			"duplicates_once",
			showMatches(m4) == "[{7,8}]" and #r4 == 0,
			"a doubled id counts once, got " .. showMatches(m4) .. " rest " .. show(r4)
		)

		local m5, r5 = Lobby.formMatches({}, 4, 2)
		expect(ctx, "empty_queue", #m5 == 0 and #r5 == 0, "an empty queue makes nothing")

		local queue = { 1, 2, 3 }
		Lobby.formMatches(queue, 2, 2)
		expect(
			ctx,
			"queue_untouched",
			show(queue) == "{1,2,3}",
			"formMatches must not edit the caller's table, got " .. show(queue)
		)
	end,
}
