--!strict

-- Starts from m06-drone-wrench.
-- Not part of the default suite. Asserts parallel_luau_work.luau.
-- Pure calls only: no Actor is created, so it runs anywhere.

local Work = require(script.Parent:WaitForChild("parallel_luau_work")) :: {
	phaseFor: (operation: string) -> string,
	splitIntoBatches: (count: number, actors: number) -> { number },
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

local function describe(batches: { number }): string
	local parts = {}
	for _, n in batches do
		table.insert(parts, tostring(n))
	end
	return "{" .. table.concat(parts, ", ") .. "}"
end

local function fair(batches: { number }, count: number, actors: number): boolean
	if #batches ~= actors then
		return false
	end
	local total, low, high = 0, math.huge, -math.huge
	for _, n in batches do
		total += n
		low = math.min(low, n)
		high = math.max(high, n)
	end
	return total == count and high - low <= 1
end

return {
	name = "parallel-luau",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		expect(
			ctx,
			"raycast_parallel",
			Work.phaseFor("Raycast") == "parallel",
			"WorldRoot:Raycast is Thread Safety: Safe"
		)
		expect(ctx, "noise_parallel", Work.phaseFor("math.noise") == "parallel", "math.noise is plain Luau math")
		expect(
			ctx,
			"path_serial",
			Work.phaseFor("ComputeAsync") == "serial",
			"Path:ComputeAsync is Thread Safety: Unsafe"
		)
		expect(
			ctx,
			"voxels_serial",
			Work.phaseFor("WriteVoxels") == "serial",
			"WriteVoxels must be called in the serial phase"
		)
		expect(
			ctx,
			"require_serial",
			Work.phaseFor("require") == "serial",
			"require cannot run in a desynchronized phase"
		)
		expect(
			ctx,
			"unknown_serial",
			Work.phaseFor("SomethingNew") == "serial",
			"an API with no safety level is Unsafe by default"
		)

		local even = Work.splitIntoBatches(32, 4)
		expect(ctx, "split_even", fair(even, 32, 4), "32 jobs on 4 actors, got " .. describe(even))
		local uneven = Work.splitIntoBatches(10, 4)
		expect(
			ctx,
			"split_remainder",
			fair(uneven, 10, 4),
			"10 jobs on 4 actors must keep every job, got " .. describe(uneven)
		)
		local few = Work.splitIntoBatches(3, 8)
		expect(ctx, "split_few", fair(few, 3, 8), "3 jobs on 8 actors, got " .. describe(few))
	end,
}
