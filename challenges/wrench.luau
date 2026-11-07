--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for a server-timed wrench charge.
-- Calls the live CombatService. Run it from the server script's
-- require cache. A nil charge must still deal WRENCH_DAMAGE so the
-- default wrench_kill samples stay valid. Not part of the default suite.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: {
	WRENCH_DAMAGE: number,
}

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

local function healthOf(root: BasePart): number
	local health = root:GetAttribute("Health")
	if typeof(health) == "number" then
		return health
	end
	return -1
end

local function place(player: Player, cf: CFrame)
	local character = player.Character
	if character then
		character:PivotTo(cf)
	end
end

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	if character == nil then
		return nil
	end
	return character:FindFirstChildOfClass("Humanoid")
end

local function equipWrench(player: Player): boolean
	local character = player.Character
	if character == nil then
		return false
	end
	local equipped = character:FindFirstChild("Wrench")
	if equipped and equipped:IsA("Tool") then
		return true
	end
	local backpack = player:FindFirstChild("Backpack")
	local stored = backpack and backpack:FindFirstChild("Wrench")
	local humanoid = humanoidOf(player)
	if stored and stored:IsA("Tool") and humanoid then
		humanoid:EquipTool(stored)
	end
	return waitFor(2, function()
		local tool = character:FindFirstChild("Wrench")
		return tool ~= nil and tool:IsA("Tool")
	end)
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

type CombatApi = {
	trySwing: (player: Player, origin: unknown, direction: unknown, charge: number?) -> string,
	beginCharge: ((player: Player) -> ())?,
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
	if player == nil then
		check("charge_reject_high", false, "no player")
		return
	end

	local idle = pause(45, function()
		return phase() == "Idle" or phase() == ""
	end)
	if not idle and phase() ~= "Active" and phase() ~= "Overtime" then
		check("charge_reject_high", false, "phase was " .. phase())
		return
	end

	workspace:SetAttribute("TestRoundSeconds", 20)
	workspace:SetAttribute("TestCooldownSeconds", 0.5)

	local RoundService = require(serverModule("RoundService")) :: RoundApi
	local CombatService = require(serverModule("CombatService")) :: CombatApi
	if phase() == "Idle" or phase() == "" then
		RoundService.requestStart(player)
	end

	local ready = pause(3, function()
		return droneRoot() ~= nil
	end) and equipWrench(player)
	local root = droneRoot()
	local beginCharge = CombatService.beginCharge
	if not ready or root == nil or beginCharge == nil then
		check(
			"charge_reject_high",
			false,
			if beginCharge == nil then "beginCharge is missing" else "wrench or drone missing"
		)
		check("charge_reject_unearned", false, "setup failed")
		check("charge_tap", false, "setup failed")
		check("charge_full", false, "setup failed")
		workspace:SetAttribute("TestRoundSeconds", nil)
		workspace:SetAttribute("TestCooldownSeconds", nil)
		return
	end

	local function swing(charge: number?): (string, number)
		local current = droneRoot()
		local character = player.Character
		local head = character and character:FindFirstChild("Head")
		if current == nil or head == nil or not head:IsA("BasePart") then
			return "rejected", -1
		end
		place(player, CFrame.new(current.Position + Vector3.new(6, 3, 0)))
		task.wait(0.05)
		current = droneRoot()
		head = player.Character and player.Character:FindFirstChild("Head")
		if current == nil or head == nil or not head:IsA("BasePart") then
			return "rejected", -1
		end
		local before = healthOf(current)
		local result = CombatService.trySwing(player, head.Position, current.Position - head.Position, charge)
		task.wait(0.05)
		local after = if current.Parent then healthOf(current) else -1
		return result, before - after
	end

	local startHealth = healthOf(root)
	beginCharge(player)
	task.wait(1.25)
	local highResult, highDrop = swing(2)
	check(
		"charge_reject_high",
		highResult == "rejected" and highDrop == 0,
		string.format("result=%s drop=%.1f", highResult, highDrop)
	)

	beginCharge(player)
	task.wait(0.12)
	local earlyResult, earlyDrop = swing(1)
	check(
		"charge_reject_unearned",
		earlyResult == "rejected" and earlyDrop == 0,
		string.format("result=%s drop=%.1f", earlyResult, earlyDrop)
	)

	local tapResult, tapDrop = swing(nil)
	check(
		"charge_tap",
		tapResult == "hit" and math.abs(tapDrop - Config.WRENCH_DAMAGE) < 0.2,
		string.format("result=%s drop=%.1f wanted %d", tapResult, tapDrop, Config.WRENCH_DAMAGE)
	)

	task.wait(0.5)
	beginCharge(player)
	task.wait(1.15)
	local fullResult, fullDrop = swing(1.2)
	local fullDamage = Config.WRENCH_DAMAGE + 16
	check(
		"charge_full",
		fullResult == "hit" and math.abs(fullDrop - fullDamage) < 0.2,
		string.format("result=%s drop=%.1f wanted %d from %d", fullResult, fullDrop, fullDamage, startHealth)
	)

	workspace:SetAttribute("TestRoundSeconds", nil)
	workspace:SetAttribute("TestCooldownSeconds", nil)
end

return {
	name = "wrench charge",
	milestone = "m06-drone-wrench",
	run = run,
}
