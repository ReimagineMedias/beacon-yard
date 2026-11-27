--!strict
-- Teams are a service, not a folder you invent. A Team instance lives
-- under the Teams service, and AutoAssignable puts players on it. The
-- scoreboard groups anyone whose Team is Drillers.
-- https://create.roblox.com/docs/en-us/players/teams

local Players = game:GetService("Players")
local Teams = game:GetService("Teams")

local TeamService = {}
TeamService.deps = {}

function TeamService.start()
	local existing = Teams:FindFirstChild("Drillers")
	local team = if existing ~= nil and existing:IsA("Team") then existing else Instance.new("Team")
	team.Name = "Drillers"
	team.TeamColor = BrickColor.new("Cyan")
	team.AutoAssignable = true
	team.Parent = Teams

	local function assign(player: Player)
		player.Team = team
	end

	Players.PlayerAdded:Connect(assign)
	for _, player in Players:GetPlayers() do
		assign(player)
	end
end

return TeamService
