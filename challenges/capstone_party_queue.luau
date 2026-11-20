--!strict

-- Starts from m14-ship.
-- Not part of the default suite. Capstone project 6: atomic party matchmaking.

local PartyQueue = require(script.Parent:WaitForChild("capstone_party_queue_work")) :: {
	planMatches: (
		parties: { { members: { number }, at: number } },
		now: number,
		maxSize: number,
		minPlayers: number,
		waitSeconds: number
	) -> ({ { number } }, { { members: { number }, at: number } }),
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

local function showNums(list: { number }): string
	local parts: { string } = {}
	for _, value in list do
		table.insert(parts, tostring(value))
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

local function showMatches(matches: { { number } }): string
	local parts: { string } = {}
	for _, match in matches do
		table.insert(parts, showNums(match))
	end
	return "[" .. table.concat(parts, ";") .. "]"
end

local function showWaiting(parties: { { members: { number }, at: number } }): string
	local parts: { string } = {}
	for _, party in parties do
		table.insert(parts, showNums(party.members))
	end
	return "[" .. table.concat(parts, ";") .. "]"
end

return {
	name = "capstone-party-queue",
	milestone = "m14-ship",
	run = function(ctx: ChallengeCtx?)
		-- 1. Never split a 3-player party; let the solo behind it fill seat 4.
		local q1 = {
			{ members = { 1, 2, 3 }, at = 100 },
			{ members = { 4, 5 }, at = 101 },
			{ members = { 6 }, at = 102 },
		}
		local m1, w1 = PartyQueue.planMatches(q1, 105, 4, 2, 20)
		expect(
			ctx,
			"party_never_split",
			showMatches(m1) == "[{1,2,3,6}]" and showWaiting(w1) == "[{4,5}]",
			"got matches " .. showMatches(m1) .. " waiting " .. showWaiting(w1)
		)

		-- 2. After waitSeconds, a partial group >= minPlayers launches; below minPlayers waits.
		local q2 = {
			{ members = { 10, 11 }, at = 100 },
			{ members = { 12 }, at = 100 },
		}
		local m2, w2 = PartyQueue.planMatches(q2, 125, 4, 2, 20)
		expect(
			ctx,
			"timeout_launches_partial",
			showMatches(m2) == "[{10,11,12}]" and #w2 == 0,
			"timeout got matches " .. showMatches(m2) .. " waiting " .. showWaiting(w2)
		)

		local m2b, w2b = PartyQueue.planMatches({ { members = { 20 }, at = 100 } }, 130, 4, 2, 20)
		expect(
			ctx,
			"below_min_still_waits",
			#m2b == 0 and showWaiting(w2b) == "[{20}]",
			"solo below minPlayers got matches " .. showMatches(m2b) .. " waiting " .. showWaiting(w2b)
		)

		-- 3. Oversized party stays in waiting and does not block smaller parties behind it.
		local q3 = {
			{ members = { 1, 2, 3, 4, 5 }, at = 100 },
			{ members = { 6, 7 }, at = 101 },
			{ members = { 8, 9 }, at = 102 },
		}
		local m3, w3 = PartyQueue.planMatches(q3, 105, 4, 2, 20)
		expect(
			ctx,
			"oversized_does_not_block",
			showMatches(m3) == "[{6,7,8,9}]" and showWaiting(w3) == "[{1,2,3,4,5}]",
			"oversized got matches " .. showMatches(m3) .. " waiting " .. showWaiting(w3)
		)

		-- 4. Duplicate userIds count once, first appearance wins.
		local q4 = {
			{ members = { 1, 1, 2 }, at = 100 },
			{ members = { 2, 3, 4 }, at = 101 },
		}
		local m4, w4 = PartyQueue.planMatches(q4, 105, 4, 2, 20)
		expect(
			ctx,
			"dedup_across_parties",
			showMatches(m4) == "[{1,2,3,4}]" and #w4 == 0,
			"dedup got matches " .. showMatches(m4) .. " waiting " .. showWaiting(w4)
		)

		-- 5. Input tables are never mutated.
		local origMembers = { 1, 1, 2 }
		local q5 = { { members = origMembers, at = 100 } }
		PartyQueue.planMatches(q5, 105, 4, 2, 20)
		expect(
			ctx,
			"input_untouched",
			showNums(origMembers) == "{1,1,2}" and #q5 == 1,
			"planMatches mutated caller input: " .. showNums(origMembers)
		)
	end,
}
