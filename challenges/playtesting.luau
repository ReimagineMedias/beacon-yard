--!strict

-- Starts from m03-coins-count.
-- Level 3 check for playtesting.
-- The server boot script must set workspace.PlaytestMode to "Server"
-- while RunService:IsServer() is true. Stock never sets that attribute.
-- Run during Play, from the server. Run mode has no player, so it fails.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

type ChallengeContext = {
	name: string?,
}

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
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

local function run(ctx: ChallengeContext?)
	if ctx ~= nil and typeof(ctx) ~= "table" then
		fail("playtesting_mode", "ctx must be a table or nil")
		return
	end

	if not RunService:IsServer() then
		fail("playtesting_mode", "run this from the server. IsServer() is false here.")
		return
	end

	local appeared = waitFor(10, function()
		return workspace:FindFirstChild("Yard") ~= nil
	end)
	if not appeared then
		fail("playtesting_mode", "Workspace.Yard did not appear. Press Play and wait for the server.")
		return
	end

	local playerArrived = waitFor(5, function()
		return #Players:GetPlayers() >= 1
	end)
	if not playerArrived then
		fail("playtesting_player", "no player. Use Play, not Run. Run inserts nobody.")
		return
	end

	local mode = workspace:GetAttribute("PlaytestMode")
	if mode == "Server" then
		pass("playtesting_mode")
	else
		fail("playtesting_mode", "PlaytestMode is " .. tostring(mode) .. ", expected Server")
	end
end

return {
	name = "playtesting",
	milestone = "m03-coins-count",
	run = run,
}
