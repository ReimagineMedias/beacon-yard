--!strict

-- Starts from m14-ship.
-- Not part of the default suite. Capstone project 1: Swarm drone in-game check.
-- Run it with RunGameTests:Invoke("capstone_swarm", "capstone-swarm") (see challenges/README.md); the
-- runner requires it in the server script's require cache.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

type ChallengeCtx = {
	player: Player?,
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local function report(ctx: ChallengeCtx?, name: string, ok: boolean, reason: string)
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

local function equipWrench(player: Player): boolean
	local character = player.Character
	if character == nil then
		return false
	end
	local equipped = character:FindFirstChild("Wrench")
	if equipped ~= nil and equipped:IsA("Tool") then
		return true
	end
	local backpack = player:FindFirstChild("Backpack")
	local stored = if backpack then backpack:FindFirstChild("Wrench") else nil
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if stored ~= nil and stored:IsA("Tool") and humanoid ~= nil then
		humanoid:EquipTool(stored)
	end
	return waitFor(2, function()
		local tool = character:FindFirstChild("Wrench")
		return tool ~= nil and tool:IsA("Tool")
	end)
end

local function run(ctx: ChallengeCtx?)
	local player = if ctx ~= nil and ctx.player ~= nil then ctx.player else Players:GetPlayers()[1]
	if player == nil then
		report(ctx, "swarm_player", false, "no player in the server")
		return
	end

	local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
	local configModule = if sharedFolder then sharedFolder:FindFirstChild("Config") else nil
	local serverFolder = ServerScriptService:FindFirstChild("Server")
	local combatModule = if serverFolder then serverFolder:FindFirstChild("CombatService") else nil
	if
		configModule == nil
		or not configModule:IsA("ModuleScript")
		or combatModule == nil
		or not combatModule:IsA("ModuleScript")
	then
		report(ctx, "swarm_modules", false, "Shared.Config or Server.CombatService is missing")
		return
	end

	local Config = require(configModule) :: { [string]: unknown }
	local CombatService = require(combatModule) :: {
		trySwing: (player: Player, origin: unknown, direction: unknown) -> string,
	}

	local swarmMax = Config.SWARM_MAX_HEALTH
	local wrenchDamage = Config.WRENCH_DAMAGE
	local droneMax = Config.DRONE_MAX_HEALTH
	local configOk = typeof(swarmMax) == "number" and swarmMax > 0 and wrenchDamage == 34 and droneMax == 100
	report(
		ctx,
		"swarm_config",
		configOk,
		string.format(
			"need positive Config.SWARM_MAX_HEALTH (got %s) with WRENCH_DAMAGE=34 and DRONE_MAX_HEALTH=100",
			tostring(swarmMax)
		)
	)
	if not configOk or typeof(swarmMax) ~= "number" or typeof(wrenchDamage) ~= "number" then
		return
	end

	local characterReady = waitFor(5, function()
		return player.Character ~= nil and player.Character:FindFirstChild("Head") ~= nil
	end)
	if not characterReady or not equipWrench(player) then
		report(ctx, "swarm_wrench", false, "character head or Wrench tool is missing")
		return
	end

	local head = player.Character and player.Character:FindFirstChild("Head")
	if head == nil or not head:IsA("BasePart") then
		report(ctx, "swarm_wrench", false, "character Head is not a BasePart")
		return
	end

	-- An untagged part in front of the player must still miss.
	local decoy = Instance.new("Part")
	decoy.Name = "SwarmDecoy"
	decoy.Size = Vector3.new(4, 4, 4)
	decoy.Anchored = true
	decoy.CanCollide = false
	decoy.CanQuery = true
	decoy.CFrame = CFrame.new(head.Position + Vector3.new(0, 0, -6))
	decoy.Parent = workspace

	task.wait(0.45)
	local decoyResult = CombatService.trySwing(player, head.Position, decoy.Position - head.Position)
	decoy:Destroy()
	report(
		ctx,
		"swarm_ignores_untagged",
		decoyResult == "miss",
		"an untagged part must return miss, got " .. tostring(decoyResult)
	)

	-- Spawn a tagged Swarm model and swing at it through CombatService.
	local model = Instance.new("Model")
	model.Name = "SwarmTest"
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(4, 4, 4)
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = true
	root.CFrame = CFrame.new(head.Position + Vector3.new(0, 0, -6))
	root:SetAttribute("Health", swarmMax)
	CollectionService:AddTag(root, "Swarm")
	root.Parent = model
	model.PrimaryPart = root
	model.Parent = workspace

	task.wait(0.45)
	local firstResult = CombatService.trySwing(player, head.Position, root.Position - head.Position)
	local afterFirst = root:GetAttribute("Health")
	local expectedFirst = swarmMax - wrenchDamage
	local firstOk = firstResult == "hit"
		and (if expectedFirst <= 0 then model.Parent == nil else afterFirst == expectedFirst)
	report(
		ctx,
		"swarm_first_hit",
		firstOk,
		string.format(
			"result=%s health=%s expected=%d parent=%s",
			tostring(firstResult),
			tostring(afterFirst),
			expectedFirst,
			tostring(model.Parent)
		)
	)

	local hitsNeeded = math.ceil(swarmMax / wrenchDamage)
	for _ = 2, hitsNeeded do
		if model.Parent == nil then
			break
		end
		task.wait(0.45)
		CombatService.trySwing(player, head.Position, root.Position - head.Position)
	end

	local destroyed = model.Parent == nil
	if not destroyed then
		model:Destroy()
	end
	report(
		ctx,
		"swarm_destroyed",
		destroyed,
		string.format("expected Swarm model destroyed after %d hits of %d", hitsNeeded, wrenchDamage)
	)
end

return {
	name = "capstone-swarm",
	milestone = "m14-ship",
	run = run,
}
