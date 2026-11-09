--!strict

-- Starts from m08-crawler.
-- Level 3 check for the crawler's retry rule. Pure Luau; it needs no
-- crawler in the place. Not part of the default suite. Asserts
-- crawler_backoff_work.

local Work = require(script.Parent:WaitForChild("crawler_backoff_work")) :: {
	backoff: (fails: number) -> number,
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
	name = "crawler-backoff",
	milestone = "m08-crawler",
	run = function(ctx: ChallengeCtx?)
		local none = Work.backoff(0)
		expect(ctx, "backoff_none", none == 0, "no failures should not wait, got " .. tostring(none))
		local one = Work.backoff(1)
		expect(ctx, "backoff_first", one == 1, "one failure waits 1 second, got " .. tostring(one))
		local three = Work.backoff(3)
		expect(ctx, "backoff_doubles", three == 4, "three failures wait 4 seconds, got " .. tostring(three))
		local four = Work.backoff(4)
		expect(ctx, "backoff_reaches_cap", four == 8, "four failures wait 8 seconds, got " .. tostring(four))
		local many = Work.backoff(30)
		expect(ctx, "backoff_capped", many == 8, "the wait never passes 8 seconds, got " .. tostring(many))
	end,
}
