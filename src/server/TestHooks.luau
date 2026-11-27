--!strict

-- The two Studio command-bar hooks of a test build, kept out of
-- init.server so the boot script stays short.
--
-- The Studio command bar has its own require cache, so a test that
-- requires these services from the command bar would get a second, empty
-- copy. Requiring the suite from the Server script binds it to the same
-- cache as the running game. Invoke ServerScriptService.RunGameTests from
-- the command bar to run it. ServerScriptService.RunLoadTest runs the
-- load harness (m15): bots, crawlers, seconds.
--
-- Nothing happens in a build without ReplicatedStorage.GameTests.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local TestHooks = {}

-- `holder` is the Server script; the load report is also written to its
-- LoadReport attribute.
function TestHooks.install(holder: Instance)
	local testModule = ReplicatedStorage:FindFirstChild("GameTests")
	if not (testModule and testModule:IsA("ModuleScript")) then
		return
	end

	local runTests = require(testModule) :: () -> ()
	local runner = Instance.new("BindableFunction")
	runner.Name = "RunGameTests"
	runner.Parent = ServerScriptService
	function runner.OnInvoke(testName: string?, challengeId: string?): string
		if testName ~= nil then
			local runChallenge = require(testModule:WaitForChild("RunChallenge"))
			return if runChallenge(testName, challengeId) then "passed" else "failed"
		end
		runTests()
		return "ran"
	end

	local LoadHarness = require(script.Parent.LoadHarness)
	local loadRunner = Instance.new("BindableFunction")
	loadRunner.Name = "RunLoadTest"
	loadRunner.Parent = ServerScriptService
	function loadRunner.OnInvoke(bots: number?, crawlers: number?, seconds: number?): string
		local report = LoadHarness.format(LoadHarness.run({
			bots = bots or 50,
			crawlers = crawlers or 40,
			seconds = seconds or 20,
		}))
		print(report)
		holder:SetAttribute("LoadReport", report)
		return report
	end
end

return TestHooks
