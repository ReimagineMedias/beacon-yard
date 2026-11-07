--!strict

-- Starts from m06-drone-wrench.
-- Not part of the default suite. Capstone project: second drone tag.

local Drone = require(script.Parent:WaitForChild("work"):WaitForChild("capstone_drone")) :: {
	rayHits: (includeTags: { string }, partTag: string) -> boolean,
	healthAfter: (maxHealth: number, damage: number, hits: number) -> number,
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
	name = "capstone-drone",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		expect(ctx, "original_tag", Drone.rayHits({ "Drone" }, "Drone"), "the original Drone tag still hits")
		expect(
			ctx,
			"second_tag",
			Drone.rayHits({ "Drone", "Swarm" }, "Swarm"),
			"Swarm is on the include list and must hit"
		)
		expect(
			ctx,
			"missing_tag",
			Drone.rayHits({ "Drone" }, "Swarm") == false,
			"a tag that is not on the include list misses"
		)
		local two = Drone.healthAfter(100, 34, 2)
		expect(ctx, "two_hits", two == 32, "100 - 34 - 34 is 32, got " .. tostring(two))
		local three = Drone.healthAfter(100, 34, 3)
		expect(
			ctx,
			"three_hits_dead",
			three <= 0,
			"three hits of 34 on 100 health remove the drone, got " .. tostring(three)
		)
		local one = Drone.healthAfter(100, 34, 1)
		expect(ctx, "one_hit", one == 66, "one hit leaves 66, got " .. tostring(one))
	end,
}
