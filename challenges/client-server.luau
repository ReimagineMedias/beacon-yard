--!strict

-- Starts from m06-drone-wrench.
-- Level 3 for the client and server chapter.
-- Run during Play, server or client:
--   require(game.ReplicatedStorage.GameTests.challenges["client-server"]).run()
-- The marker has to be a server-created part under the yard.
-- Not part of the default suite.

local NAME = "client_server_marker"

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

	local yard = workspace:FindFirstChild("Yard")
	if yard == nil then
		expect(NAME, false, "Workspace.Yard is missing. Wait until the server has built the map")
		return
	end
	local marker = yard:FindFirstChild("ServerLesson")
	if marker == nil or not marker:IsA("BasePart") then
		expect(NAME, false, "Workspace.Yard.ServerLesson is not a BasePart")
		return
	end
	if marker.Anchored ~= true then
		expect(NAME, false, "ServerLesson should be anchored")
		return
	end
	expect(NAME, true, "")
end

return {
	name = "client-server",
	milestone = "m06-drone-wrench",
	run = run,
}
