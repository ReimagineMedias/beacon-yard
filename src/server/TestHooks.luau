--!strict

-- The Studio command-bar hooks of a test build, kept out of
-- init.server so the boot script stays short.
--
-- The Studio command bar has its own require cache, so a test that
-- requires these services from the command bar would get a second, empty
-- copy. Requiring the suite from the Server script binds it to the same
-- cache as the running game. Invoke ServerScriptService.RunGameTests from
-- the command bar to run it. ServerScriptService.RunLoadTest runs the
-- load harness (m15): bots, crawlers, seconds.
--
-- ServerScriptService.ResetOnboarding (m17) replays the first-time
-- experience on the same account. Invoke it with nothing (the first
-- player), a Player, a name or a UserId; then rejoin, because the client's
-- cue loop ends for good once a player is past the FTUE. It exists only
-- in Studio: the game has no separate staging place, so a published
-- server never gets it. The tester's progress really is lost: it is for a
-- test account.
--
-- The test runners need ReplicatedStorage.GameTests; without it only
-- ResetOnboarding is installed (and only in Studio).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local TestHooks = {}

-- The profile fields the reset touches.
type OnboardingData = { onboardingStep: number, drills: number }

-- Puts the player's profile back to a first session: no onboarding step and
-- no drills played, so FtueMachine.shouldSkip is false again. The
-- OnboardingStep attribute and the replicated state follow. Studio only;
-- returns false (and does nothing) anywhere else or without a profile.
function TestHooks.resetOnboarding(player: Player): boolean
	if not RunService:IsStudio() then
		warn("[TestHooks] resetOnboarding only works in Studio.")
		return false
	end
	-- Required here so the module loads without ProfileStore (the Lune checks).
	local DataService = require(script.Parent.DataService)
	local data = DataService.tryGet(player) :: OnboardingData?
	if data == nil then
		return false
	end
	data.onboardingStep = 0
	data.drills = 0
	player:SetAttribute("OnboardingStep", 0)
	DataService.syncState(player)
	return true
end

local function findPlayer(who: unknown): Player?
	if typeof(who) == "Instance" and who:IsA("Player") then
		return who
	end
	for _, player in Players:GetPlayers() do
		if who == nil or player.Name == who or player.UserId == who then
			return player
		end
	end
	return nil
end

local function installResetOnboarding()
	if not RunService:IsStudio() then
		return
	end
	local reset = Instance.new("BindableFunction")
	reset.Name = "ResetOnboarding"
	reset.Parent = ServerScriptService
	function reset.OnInvoke(who: unknown): string
		local player = findPlayer(who)
		if player == nil then
			return "no player"
		end
		return if TestHooks.resetOnboarding(player) then "reset: rejoin to see the FTUE" else "failed"
	end
end

-- `holder` is the Server script; the load report is also written to its
-- LoadReport attribute.
function TestHooks.install(holder: Instance)
	installResetOnboarding()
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
