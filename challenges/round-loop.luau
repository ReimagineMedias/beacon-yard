--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for an Overtime phase between Active and Cooldown.
-- Uses TestRoundSeconds and TestCooldownSeconds. Run it from the
-- server script's require cache so RoundService.requestStart is the
-- live function. Not part of the default suite.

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

local function promptEnabled(): boolean?
	local yard = workspace:FindFirstChild("Yard")
	local beacon = yard and yard:FindFirstChild("Beacon")
	local pedestal = beacon and beacon:FindFirstChild("Pedestal")
	local prompt = pedestal and pedestal:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		return prompt.Enabled
	end
	return nil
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

type Mark = {
	phase: string,
	at: number,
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
		check("overtime_order", false, "no player")
		return
	end

	local idle = pause(45, function()
		return phase() == "Idle"
	end)
	if not idle then
		check("overtime_order", false, "phase did not reach Idle before the check, it was " .. phase())
		return
	end

	workspace:SetAttribute("TestRoundSeconds", 1.5)
	workspace:SetAttribute("TestCooldownSeconds", 0.6)

	local seen: { Mark } = {}
	local watching = true
	local overtimeDrone = false
	local overtimePromptOff = false
	local cooldownCleared = false
	local watcher = task.spawn(function()
		local last = ""
		while watching do
			local nowPhase = phase()
			if nowPhase ~= "" and nowPhase ~= last then
				table.insert(seen, { phase = nowPhase, at = workspace:GetServerTimeNow() })
				last = nowPhase
			end
			if nowPhase == "Overtime" then
				if droneRoot() ~= nil then
					overtimeDrone = true
				end
				if promptEnabled() == false then
					overtimePromptOff = true
				end
			end
			if nowPhase == "Cooldown" and overtimeDrone and droneRoot() == nil then
				cooldownCleared = true
			end
			task.wait(0.05)
		end
	end)

	local RoundService = require(serverModule("RoundService")) :: RoundApi
	RoundService.requestStart(player)

	local finished = pause(8, function()
		local last = seen[#seen]
		return last ~= nil and last.phase == "Idle" and #seen >= 2
	end)
	watching = false
	task.cancel(watcher)

	local names = {}
	for _, mark in seen do
		table.insert(names, mark.phase)
	end
	local label = table.concat(names, " ")

	local function indexOf(name: string, fromIndex: number): number?
		for index = fromIndex, #seen do
			if seen[index].phase == name then
				return index
			end
		end
		return nil
	end

	local activeAt = indexOf("Active", 1)
	local overtimeAt = if activeAt then indexOf("Overtime", activeAt + 1) else nil
	local cooldownAt = if overtimeAt then indexOf("Cooldown", overtimeAt + 1) else nil
	local idleAt = if cooldownAt then indexOf("Idle", cooldownAt + 1) else nil
	check(
		"overtime_order",
		finished and activeAt ~= nil and overtimeAt ~= nil and cooldownAt ~= nil and idleAt ~= nil,
		"phases [" .. label .. "]"
	)

	local lengthOk = false
	local lengthReason = "missing Overtime span"
	if activeAt and overtimeAt and cooldownAt then
		local activeSpan = seen[overtimeAt].at - seen[activeAt].at
		local overtimeSpan = seen[cooldownAt].at - seen[overtimeAt].at
		lengthOk = activeSpan >= 1.15 and activeSpan <= 2.6 and overtimeSpan >= 1.15 and overtimeSpan <= 2.6
		lengthReason = string.format("active %.2f overtime %.2f", activeSpan, overtimeSpan)
	end
	check("overtime_length", lengthOk, lengthReason)
	check(
		"overtime_drone",
		overtimeDrone and overtimePromptOff,
		string.format("drone=%s promptOff=%s", tostring(overtimeDrone), tostring(overtimePromptOff))
	)

	local cooldownOk = false
	local cooldownReason = "missing cooldown span"
	if cooldownAt and idleAt then
		local cooldownSpan = seen[idleAt].at - seen[cooldownAt].at
		cooldownOk = cooldownCleared and cooldownSpan <= 1.3
		cooldownReason = string.format("cooldown %.2f cleared=%s", cooldownSpan, tostring(cooldownCleared))
	end
	check("overtime_cooldown", cooldownOk, cooldownReason)

	workspace:SetAttribute("TestRoundSeconds", nil)
	workspace:SetAttribute("TestCooldownSeconds", nil)
end

return {
	name = "round-loop overtime",
	milestone = "m06-drone-wrench",
	run = run,
}
