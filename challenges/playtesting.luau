--!strict

-- Starts from m03-coins-count.
-- Level 3 check for playtesting.
-- The server boot script must set workspace.PlaytestMode to "Server"
-- while RunService:IsServer() is true. Stock never sets that attribute.
-- Run during Play, from the server. Run mode has no player, so it fails.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

type ChallengeContext = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
	name: string?,
}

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
	local function expect(name: string, ok: boolean, reason: string)
		if type(ctx) == "table" and ctx.expect then
			ctx.expect(name, ok, reason)
		elseif ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end

	if ctx ~= nil and typeof(ctx) ~= "table" then
		expect("playtesting_mode", false, "ctx must be a table or nil")
		return
	end

	if not RunService:IsServer() then
		expect("playtesting_mode", false, "run this from the server. IsServer() is false here.")
		return
	end

	local appeared = waitFor(10, function()
		return workspace:FindFirstChild("Yard") ~= nil
	end)
	if not appeared then
		expect("playtesting_mode", false, "Workspace.Yard did not appear. Press Play and wait for the server.")
		return
	end

	local playerArrived = waitFor(5, function()
		return #Players:GetPlayers() >= 1
	end)
	if not playerArrived then
		expect("playtesting_player", false, "no player. Use Play, not Run. Run inserts nobody.")
		return
	end

	local mode = workspace:GetAttribute("PlaytestMode")
	if mode == "Server" then
		expect("playtesting_mode", true, "")
	else
		expect("playtesting_mode", false, "PlaytestMode is " .. tostring(mode) .. ", expected Server")
	end
end

return {
	name = "playtesting",
	milestone = "m03-coins-count",
	run = run,
}
