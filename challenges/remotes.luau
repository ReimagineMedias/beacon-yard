--!strict

-- Starts from m06-drone-wrench.
-- Level 3 for the remotes chapter.
-- Run during Play on the client command bar:
--   require(game.ReplicatedStorage.GameTests.challenges.remotes).run()
-- Fires Ping with a junk argument and expects the server to answer "pong".
-- Not part of the default suite.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAME = "remotes_ping"
local ORIGINALS = { "RoundState", "Feedback", "ShopOpen", "ShopBuy", "Swing" }

type Ctx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
	player: Player?,
}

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

	if not RunService:IsClient() then
		expect(NAME, false, "run this on the client. FireServer is how the test reaches the live server")
		return
	end
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	if folder == nil then
		expect(NAME, false, "ReplicatedStorage.Remotes is missing")
		return
	end
	for _, remoteName in ORIGINALS do
		local child = folder:FindFirstChild(remoteName)
		if child == nil or not child:IsA("RemoteEvent") then
			expect(NAME, false, remoteName .. " is missing. Keep the original five")
			return
		end
	end
	local ping = folder:FindFirstChild("Ping")
	if ping == nil or not ping:IsA("RemoteEvent") then
		expect(NAME, false, "Ping is not a RemoteEvent. Add it to REMOTE_NAMES and let the server create it")
		return
	end

	local got: string? = nil
	local connection = ping.OnClientEvent:Connect(function(message: unknown)
		if typeof(message) == "string" then
			got = message
		end
	end)
	ping:FireServer("nope")
	local deadline = os.clock() + 2
	while got == nil and os.clock() < deadline do
		task.wait(0.05)
	end
	connection:Disconnect()
	if got == "pong" then
		expect(NAME, true, "")
		return
	end
	expect(NAME, false, "expected pong from the server, got " .. tostring(got))
end

return {
	name = "remotes",
	milestone = "m06-drone-wrench",
	run = run,
}
