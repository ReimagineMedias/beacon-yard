--!strict

-- Runs every *.spec module in ReplicatedStorage.UnitTests with Jest-Lua
-- and prints one summary line. Jest-Lua only runs inside Roblox, so this
-- is a script in the test place: build it with
--   rojo build test.project.json -o beacon-yard-tests.rbxlx
-- open that file in Studio, and run this file's contents from the command
-- bar in Edit mode. Do not press Play: Jest-Lua needs debug.loadmodule or
-- ModuleScript.Source, which a script in a Play session may not use.
-- This place has no yard and starts no game code, because src/server is
-- mapped into ServerStorage, where scripts do not run.
--
-- The specs cover the plain-function modules (MatchRules, CrawlerBrain,
-- ShopLabels, PlaceRole, DataMigration, ReceiptRules). They need no Play session of
-- their own, so a spec fails in a fraction of a second, long before the
-- playtest in tests/ would get to it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Jest = require(ReplicatedStorage.DevPackages.Jest)

local specs = ReplicatedStorage.UnitTests

local status, result = Jest.runCLI(specs, { verbose = true, ci = false }, { specs }):awaitStatus()

if status == "Rejected" then
	print("UNIT SUITE FAILED to run: " .. tostring(result))
	return
end

local summary = result.results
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
end
