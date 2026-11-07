--!strict

-- Starts from m06-drone-wrench.
-- Not part of the default suite. Capstone project: ordered leaderboard.

local Board = require(script.Parent:WaitForChild("work"):WaitForChild("capstone_leaderboard")) :: {
	sortedScore: (profileCoins: number, clientCoins: number) -> number,
	coinsIfOrderedThrows: (profileCoins: number) -> number,
	orderedStoreName: (profileStore: string) -> string,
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

return {
	name = "capstone-leaderboard",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		local score = Board.sortedScore(155, 9999)
		expect(ctx, "profile_score", score == 155, "the ordered score is the profile, got " .. tostring(score))
		local kept = Board.coinsIfOrderedThrows(155)
		expect(ctx, "throw_keeps_coins", kept == 155, "a thrown ordered call left " .. tostring(kept))
		local name = Board.orderedStoreName("BeaconYard_v1")
		expect(ctx, "separate_store", name == "BeaconYard_v1_board", "ordered store is " .. name)
		expect(ctx, "not_the_profile_store", name ~= "BeaconYard_v1", "the ordered name must differ from BeaconYard_v1")
	end,
}
