--!strict

-- Starts from m06-drone-wrench.
-- Level 3 for the client and server chapter.
-- Run during Play, server or client:
--   require(game.ReplicatedStorage.GameTests.challenges["client-server"]).run()
-- The marker has to be a server-created part under the yard.
-- Not part of the default suite.

local NAME = "client_server_marker"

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
	local yard = workspace:FindFirstChild("Yard")
	if yard == nil then
		fail(NAME, "Workspace.Yard is missing. Wait until the server has built the map")
		return
	end
	local marker = yard:FindFirstChild("ServerLesson")
	if marker == nil or not marker:IsA("BasePart") then
		fail(NAME, "Workspace.Yard.ServerLesson is not a BasePart")
		return
	end
	if marker.Anchored ~= true then
		fail(NAME, "ServerLesson should be anchored")
		return
	end
	pass(NAME)
end

return {
	name = "client-server",
	milestone = "m06-drone-wrench",
	run = run,
}
