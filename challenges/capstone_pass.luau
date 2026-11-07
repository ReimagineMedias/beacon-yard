--!strict

-- Starts from m06-drone-wrench.
-- Not part of the default suite. Capstone project: pass trail.

local Pass = require(script.Parent:WaitForChild("work"):WaitForChild("capstone_pass")) :: {
	trailOn: (serverOwns: boolean, clientSays: boolean) -> boolean,
	speed: (baseSpeed: number, serverOwns: boolean) -> number,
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
	name = "capstone-pass",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		expect(
			ctx,
			"client_cannot_enable",
			Pass.trailOn(false, true) == false,
			"a client true does not turn the trail on"
		)
		expect(ctx, "server_enables", Pass.trailOn(true, false) == true, "server ownership turns the trail on")
		expect(ctx, "neither", Pass.trailOn(false, false) == false, "no pass means no trail")
		local plain = Pass.speed(16, false)
		local owned = Pass.speed(16, true)
		expect(
			ctx,
			"speed_unchanged",
			plain == 16 and owned == 16,
			"the trail leaves WalkSpeed at 16, got " .. tostring(owned)
		)
	end,
}
