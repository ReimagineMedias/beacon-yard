--!strict

local passCodeFor = require(script.Parent:WaitForChild("PassCode"))

type Challenge = {
	name: string,
	run: (ctx: { expect: (name: string, ok: boolean, reason: string) -> () }) -> (),
}

return function(testName: string, challengeId: string?): boolean
	local module = script.Parent:WaitForChild("challenges"):FindFirstChild(testName)
	assert(module and module:IsA("ModuleScript"), "Unknown challenge test: " .. testName)
	local challenge = require(module) :: Challenge
	assert(type(challenge.name) == "string" and type(challenge.run) == "function", "Not a challenge test: " .. testName)

	local checks = 0
	local passed = true
	challenge.run({
		expect = function(name, ok, reason)
			checks += 1
			if ok then
				print("TEST PASS " .. name)
			else
				passed = false
				print("TEST FAIL " .. name .. ": " .. reason)
			end
		end,
	})
	if checks == 0 then
		print("TEST FAIL " .. testName .. ": no checks reported")
		return false
	end
	if passed then
		print("PASS CODE: " .. passCodeFor(challengeId or testName))
	end
	return passed
end
