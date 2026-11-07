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
	player: Player?,
}

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
end

local function run(_ctx: Ctx?)
	if not RunService:IsClient() then
		fail(NAME, "run this on the client. FireServer is how the test reaches the live server")
		return
	end
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	if folder == nil then
		fail(NAME, "ReplicatedStorage.Remotes is missing")
		return
	end
	for _, remoteName in ORIGINALS do
		local child = folder:FindFirstChild(remoteName)
		if child == nil or not child:IsA("RemoteEvent") then
			fail(NAME, remoteName .. " is missing. Keep the original five")
			return
		end
	end
	local ping = folder:FindFirstChild("Ping")
	if ping == nil or not ping:IsA("RemoteEvent") then
		fail(NAME, "Ping is not a RemoteEvent. Add it to REMOTE_NAMES and let the server create it")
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
		pass(NAME)
		return
	end
	fail(NAME, "expected pong from the server, got " .. tostring(got))
end

return {
	name = "remotes",
	milestone = "m06-drone-wrench",
	run = run,
}
