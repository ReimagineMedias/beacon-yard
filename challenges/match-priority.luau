--!strict

-- Starts from m11-two-places.
-- Level 3 check for the queue's priority rule. Pure Luau; it needs no
-- queue and no second place. Not part of the default suite. Asserts
-- match_priority_work.

local Work = require(script.Parent:WaitForChild("match_priority_work")) :: {
	priority: (ownsPass: boolean, afterFailedTeleport: boolean) -> number,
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
	name = "match-priority",
	milestone = "m11-two-places",
	run = function(ctx: ChallengeCtx?)
		local plain = Work.priority(false, false)
		expect(ctx, "priority_plain", plain == 0, "a plain player keeps priority 0, got " .. tostring(plain))
		local pass = Work.priority(true, false)
		expect(ctx, "priority_pass", pass > plain, "a pass owner should outrank a plain player, got " .. tostring(pass))
		local retry = Work.priority(false, true)
		expect(
			ctx,
			"priority_retry",
			retry > pass,
			"a failed-teleport retry should outrank a pass owner, got " .. tostring(retry)
		)
		local both = Work.priority(true, true)
		expect(
			ctx,
			"priority_not_summed",
			both == retry,
			"both takes the higher number, not the sum, got " .. tostring(both)
		)
	end,
}
