--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check: a stunned drone retreats, then chases again.
-- Requires the live DroneService, so run it from the server script's
-- require cache. Not part of the default suite.

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
end

local function expect(name: string, ok: boolean, reason: string)
	if ok then
		pass(name)
	else
		fail(name, reason)
	end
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

local function phase(): string
	local value = workspace:GetAttribute("RoundPhase")
	if typeof(value) == "string" then
		return value
	end
	return ""
end

local function droneRoot(): BasePart?
	local yard = workspace:FindFirstChild("Yard")
	local model = yard and yard:FindFirstChild("Drone")
	if model and model:IsA("Model") then
		local root = model:FindFirstChild("Root")
		if root and root:IsA("BasePart") then
			return root
		end
	end
	return nil
end

local function place(player: Player, cf: CFrame)
	local character = player.Character
	if character then
		character:PivotTo(cf)
	end
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function serverModule(name: string): ModuleScript
	local server = ServerScriptService:WaitForChild("Server")
	local child = server:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error(name .. " is not a ModuleScript")
	end
	return child
end

type RoundApi = {
	requestStart: (player: Player) -> (),
}

type DroneApi = {
	damage: (amount: number) -> (),
}

type ChallengeContext = {
	player: Player?,
	expect: ((string, boolean, string) -> ())?,
	waitFor: ((number, () -> boolean) -> boolean)?,
}

local function run(ctx: ChallengeContext?)
	local check = if ctx and ctx.expect then ctx.expect else expect
	local pause = if ctx and ctx.waitFor then ctx.waitFor else waitFor
	local player = if ctx and ctx.player then ctx.player else Players:GetPlayers()[1]
	if player == nil or player.Character == nil then
		check("stun_retreat", false, "no character")
		return
	end

	local idle = pause(45, function()
		return phase() == "Idle" or phase() == ""
	end)
	if not idle and phase() ~= "Active" and phase() ~= "Overtime" then
		check("stun_retreat", false, "could not find a quiet phase, it was " .. phase())
		return
	end

	workspace:SetAttribute("TestRoundSeconds", 12)
	workspace:SetAttribute("TestCooldownSeconds", 0.5)

	local RoundService = require(serverModule("RoundService")) :: RoundApi
	local DroneService = require(serverModule("DroneService")) :: DroneApi
	if phase() == "Idle" or phase() == "" then
		RoundService.requestStart(player)
	end

	local spawned = pause(3, function()
		return droneRoot() ~= nil
	end)
	local root = droneRoot()
	if not spawned or root == nil then
		check("stun_retreat", false, "drone did not spawn")
		check("chase_resumes", false, "no drone")
		workspace:SetAttribute("TestRoundSeconds", nil)
		workspace:SetAttribute("TestCooldownSeconds", nil)
		return
	end

	local character = player.Character
	local playerRoot = character and character:FindFirstChild("HumanoidRootPart")
	if playerRoot == nil or not playerRoot:IsA("BasePart") then
		check("stun_retreat", false, "no HumanoidRootPart")
		return
	end

	place(player, CFrame.new(root.Position + Vector3.new(10, 3, 0)))
	task.wait(0.1)
	root = droneRoot()
	if root == nil then
		check("stun_retreat", false, "drone vanished before the stun")
		return
	end

	DroneService.damage(1)
	local stunnedUntil = root:GetAttribute("StunnedUntil")
	local stunStarted = typeof(stunnedUntil) == "number" and stunnedUntil > workspace:GetServerTimeNow()
	local origin = root.Position
	task.wait(0.5)
	root = droneRoot()
	if root == nil or not stunStarted then
		check("stun_retreat", false, "stun did not stick")
		check("chase_resumes", false, "no drone after stun")
		return
	end

	local delta = flat(root.Position - origin)
	local toward = flat(playerRoot.Position - origin)
	local retreated = toward.Magnitude > 1 and delta.Magnitude > 1.5 and delta:Dot(toward) < 0
	check("stun_retreat", retreated, string.format("delta %s toward %s", tostring(delta), tostring(toward)))

	local released = pause(2, function()
		local current = droneRoot()
		if current == nil then
			return false
		end
		local untilTime = current:GetAttribute("StunnedUntil")
		return typeof(untilTime) == "number" and untilTime <= workspace:GetServerTimeNow()
	end)
	root = droneRoot()
	if not released or root == nil then
		check("chase_resumes", false, "stun did not end")
		return
	end

	place(player, CFrame.new(root.Position + Vector3.new(12, 3, 0)))
	task.wait(0.05)
	root = droneRoot()
	playerRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root == nil or playerRoot == nil or not playerRoot:IsA("BasePart") then
		check("chase_resumes", false, "lost the drone or the character")
		return
	end
	local before = flat(playerRoot.Position - root.Position).Magnitude
	task.wait(0.45)
	root = droneRoot()
	if root == nil then
		check("chase_resumes", false, "drone despawned during the chase")
		return
	end
	local after = flat(playerRoot.Position - root.Position).Magnitude
	check("chase_resumes", after < before - 1.2, string.format("distance %.2f -> %.2f", before, after))

	workspace:SetAttribute("TestRoundSeconds", nil)
	workspace:SetAttribute("TestCooldownSeconds", nil)
end

return {
	name = "drone stun retreat",
	milestone = "m06-drone-wrench",
	run = run,
}
