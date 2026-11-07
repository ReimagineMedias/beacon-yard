--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check: Spectators exists and is not auto-assigned.
-- Every current player stays on Drillers and carries YardTeam.
-- Not part of the default suite.

local Players = game:GetService("Players")
local Teams = game:GetService("Teams")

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

local function run(_ctx: { player: Player? }?)
	local spectators = Teams:FindFirstChild("Spectators")
	local colorOk = false
	local autoOff = false
	if spectators ~= nil and spectators:IsA("Team") then
		autoOff = spectators.AutoAssignable == false
		colorOk = spectators.TeamColor == BrickColor.new("Really red")
	end
	expect(
		"spectators_team",
		spectators ~= nil and spectators:IsA("Team") and autoOff and colorOk,
		string.format("found=%s auto=%s color=%s", tostring(spectators), tostring(autoOff), tostring(colorOk))
	)

	local players = Players:GetPlayers()
	if #players == 0 then
		fail("yard_team", "no player in the server")
		print("TEST SUITE DONE")
		return
	end

	local problems = {}
	for _, player in players do
		local teamName = if player.Team then player.Team.Name else ""
		local attribute = player:GetAttribute("YardTeam")
		if teamName ~= "Drillers" or attribute ~= "Drillers" then
			table.insert(problems, player.Name .. " team=" .. teamName .. " attribute=" .. tostring(attribute))
		end
	end
	expect("yard_team", #problems == 0, if #problems == 0 then "ok" else table.concat(problems, " | "))

	print("TEST SUITE DONE")
end

return {
	name = "players-teams-chat",
	milestone = "m06-drone-wrench",
	run = run,
}
