--!strict

-- Sent as the script of an Open Cloud Luau execution task by
-- scripts/run-luau-tests.mjs. The task loads the published test place
-- (test.project.json: the specs, Jest-Lua and src/server in ServerStorage,
-- so no game code starts) and runs every spec with Jest-Lua on a real
-- Roblox server. The job reads the result from the printed summary line,
-- never from silence: no "UNIT SUITE DONE" line is a failure.
--
-- Not verified yet: whether Jest-Lua can load modules inside a task. If it
-- cannot, the summary says UNIT SUITE FAILED to run and the job fails,
-- and the Lune runner (lune run scripts/lune/specs) stays the gate.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

type Summary = { numFailedTests: number, numFailedTestSuites: number, numPassedTests: number }
type JestApi = {
	runCLI: (
		root: Instance,
		options: { [string]: unknown },
		projects: { Instance }
	) -> { awaitStatus: (self: unknown) -> (string, unknown) },
}

local Jest = require(ReplicatedStorage:WaitForChild("DevPackages"):WaitForChild("Jest")) :: JestApi

local specs = ReplicatedStorage:WaitForChild("UnitTests")
local status, result = Jest.runCLI(specs, { verbose = false, ci = true }, { specs }):awaitStatus()

if status == "Rejected" then
	print("UNIT SUITE FAILED to run: " .. tostring(result))
	error("Jest-Lua did not run")
end

local summary = (result :: { results: Summary }).results
if summary.numFailedTests == 0 and summary.numFailedTestSuites == 0 then
	print(string.format("UNIT SUITE DONE: %d tests passed", summary.numPassedTests))
else
	print(
		string.format(
			"UNIT SUITE FAILED: %d tests failed, %d suites failed",
			summary.numFailedTests,
			summary.numFailedTestSuites
		)
	)
	error("unit specs failed")
end
return summary.numPassedTests
