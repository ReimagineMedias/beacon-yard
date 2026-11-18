--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for ecosystem tools: the version rule that package managers
-- such as Wally (and Cargo, which it copies) use. It reads only
-- work/version_req.luau. The version numbers are made up for the test.
-- Not part of the default suite.

local VersionReq = require(script.Parent:WaitForChild("work"):WaitForChild("version_req")) :: {
	satisfies: (requirement: string, version: string) -> boolean,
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

local function fits(requirement: string, version: string): boolean?
	local ok, result = pcall(VersionReq.satisfies, requirement, version)
	if ok then
		return result
	end
	return nil
end

local function run(ctx: ChallengeCtx?)
	expect(
		ctx,
		"req_caret_major",
		fits("1.2.3", "1.9.0") == true and fits("1.2.3", "2.0.0") == false and fits("1.2.3", "1.2.2") == false,
		"1.2.3 means ^1.2.3: 1.9.0 fits, 2.0.0 does not, and 1.2.2 is older than asked"
	)

	expect(
		ctx,
		"req_caret_is_default",
		fits("^1.2.3", "1.2.3") == true and fits("^1.2.3", "1.9.9") == true and fits("^1.2.3", "2.0.0") == false,
		"^1.2.3 behaves exactly like 1.2.3"
	)

	expect(
		ctx,
		"req_zero_minor",
		fits("0.7.5", "0.7.9") == true and fits("0.7.5", "0.8.0") == false and fits("0.7.5", "0.7.4") == false,
		"below 1.0.0 the minor number is the breaking one: 0.7.9 fits 0.7.5, 0.8.0 does not"
	)

	expect(
		ctx,
		"req_zero_patch",
		fits("0.0.3", "0.0.3") == true and fits("^0.0.3", "0.0.3") == true and fits("0.0.3", "0.0.4") == false,
		"0.0.3 (and ^0.0.3) allows exactly 0.0.3"
	)

	expect(
		ctx,
		"req_tilde",
		fits("~1.2.3", "1.2.9") == true and fits("~1.2.3", "1.3.0") == false and fits("~1.2.3", "1.2.2") == false,
		"~1.2.3 allows patch changes only"
	)

	expect(
		ctx,
		"req_exact",
		fits("=1.2.3", "1.2.3") == true and fits("=1.2.3", "1.2.4") == false,
		"=1.2.3 allows exactly 1.2.3"
	)

	expect(
		ctx,
		"req_numeric_order",
		fits("1.9.0", "1.10.0") == true and fits("1.10.0", "1.9.0") == false and fits("banana", "1.0.0") == false,
		"compare numbers, not text (1.10.0 is newer than 1.9.0), and junk input is false, not an error"
	)

	print("TEST SUITE DONE")
end

return {
	name = "ecosystem-tools",
	milestone = "m06-drone-wrench",
	run = run,
}
