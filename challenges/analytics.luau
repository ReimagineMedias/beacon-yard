--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check: round_ended is logged once when the phase returns to Idle.
-- Value is SURVIVAL_BONUS (10) when that player's health is above 0, else 0.
-- Not part of the default suite. Require from the server script's cache.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: {
	SURVIVAL_BONUS: number,
}

type AnalyticsApi = {
	log: (player: Player, eventName: string, value: number?) -> (),
}

type RoundApi = {
	requestStart: (player: Player) -> (),
}

type Ctx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
	player: Player?,
}

type Call = {
	player: Player,
	name: string,
	value: number?,
}

local function serverModule(name: string): ModuleScript
	local server = ServerScriptService:WaitForChild("Server")
	local child = server:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error(name .. " is not a ModuleScript")
	end
	return child
end

local Analytics = require(serverModule("Analytics")) :: AnalyticsApi
local RoundService = require(serverModule("RoundService")) :: RoundApi

local function phase(): string
	local value = workspace:GetAttribute("RoundPhase")
	if typeof(value) == "string" then
		return value
	end
	return ""
end

local function waitFor(seconds: number, predicate: () -> boolean): boolean
	local deadline = os.clock() + seconds
	while os.clock() < deadline do
		if predicate() then
			return true
		end
		task.wait(0.05)
	end
	return predicate()
end

local function healthOf(player: Player): number
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		return humanoid.Health
	end
	return 0
end

local function run(ctx: Ctx?)
	local function expect(name: string, ok: boolean, reason: string)
		if type(ctx) == "table" and ctx.expect then
			ctx.expect(name, ok, reason)
		elseif ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end

	local player = if ctx and ctx.player then ctx.player else Players:GetPlayers()[1]
	if player == nil then
		expect("round_ended", false, "no player in the server")
		print("TEST SUITE DONE")
		return
	end

	local calls: { Call } = {}
	local original = Analytics.log
	local function finish()
		Analytics.log = original
		workspace:SetAttribute("TestRoundSeconds", nil)
		workspace:SetAttribute("TestCooldownSeconds", nil)
	end

	Analytics.log = function(target: Player, eventName: string, value: number?)
		table.insert(calls, { player = target, name = eventName, value = value })
		original(target, eventName, value)
	end

	local idleReady = waitFor(50, function()
		return phase() == "Idle"
	end)
	if not idleReady then
		expect("round_ended", false, "phase did not return to Idle before the check")
		finish()
		print("TEST SUITE DONE")
		return
	end

	workspace:SetAttribute("TestRoundSeconds", 1)
	workspace:SetAttribute("TestCooldownSeconds", 1)
	RoundService.requestStart(player)

	local finished = waitFor(10, function()
		if phase() ~= "Idle" then
			return false
		end
		for _, call in calls do
			if call.name == "round_ended" and call.player == player then
				return true
			end
		end
		return false
	end)

	local expected = if healthOf(player) > 0 then Config.SURVIVAL_BONUS else 0
	local matched = 0
	local seenValue: number? = nil
	for _, call in calls do
		if call.name == "round_ended" and call.player == player then
			matched += 1
			seenValue = call.value
		end
	end
	expect(
		"round_ended",
		finished and matched == 1 and seenValue == expected,
		string.format(
			"finished=%s count=%d value=%s expected=%d health=%s",
			tostring(finished),
			matched,
			tostring(seenValue),
			expected,
			tostring(healthOf(player))
		)
	)

	finish()
	print("TEST SUITE DONE")
end

return {
	name = "analytics",
	milestone = "m06-drone-wrench",
	run = run,
}
