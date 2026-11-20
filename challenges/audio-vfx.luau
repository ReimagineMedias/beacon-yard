--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check: LampMotes.Rate is 30 while RoundPhase is Active, and 8 otherwise.
-- Not part of the default suite. Require from the server script's cache.

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

type RoundApi = {
	requestStart: (player: Player) -> (),
}

type Ctx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
	player: Player?,
}

local function serverModule(name: string): ModuleScript
	local server = ServerScriptService:WaitForChild("Server")
	local child = server:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error(name .. " is not a ModuleScript")
	end
	return child
end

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

local function motes(): ParticleEmitter?
	local yard = workspace:FindFirstChild("Yard")
	local exhibit = yard and yard:FindFirstChild("PhysicsExhibit")
	local lamp = exhibit and exhibit:FindFirstChild("Lamp")
	local emitter = lamp and lamp:FindFirstChild("LampMotes")
	if emitter and emitter:IsA("ParticleEmitter") then
		return emitter
	end
	return nil
end

local function finish()
	workspace:SetAttribute("TestRoundSeconds", nil)
	workspace:SetAttribute("TestCooldownSeconds", nil)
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
		expect("lamp_rate", false, "no player in the server")
		print("TEST SUITE DONE")
		return
	end

	local emitter = motes()
	if emitter == nil then
		expect("lamp_rate", false, "LampMotes is missing")
		print("TEST SUITE DONE")
		return
	end

	local idleReady = waitFor(50, function()
		return phase() == "Idle"
	end)
	if not idleReady then
		expect("lamp_rate", false, "phase did not return to Idle before the check")
		print("TEST SUITE DONE")
		return
	end

	expect("lamp_rate_idle", emitter.Rate == 8, "rate " .. tostring(emitter.Rate))

	workspace:SetAttribute("TestRoundSeconds", 1)
	workspace:SetAttribute("TestCooldownSeconds", 1)
	RoundService.requestStart(player)

	local sawActive = waitFor(5, function()
		return phase() == "Active" and emitter.Rate == 30
	end)
	expect("lamp_rate_active", sawActive, "phase " .. phase() .. " rate " .. tostring(emitter.Rate))

	local back = waitFor(8, function()
		return phase() == "Idle" and emitter.Rate == 8
	end)
	expect("lamp_rate_restored", back, "phase " .. phase() .. " rate " .. tostring(emitter.Rate))

	finish()
	print("TEST SUITE DONE")
end

return {
	name = "audio-vfx",
	milestone = "m06-drone-wrench",
	run = run,
}
