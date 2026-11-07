# Players level 3: a spectators team that does not steal the list

Starts from `m06-drone-wrench`.

The check is `challenges/players-teams-chat.luau`. It is not part of the default suite.

`Teams.Spectators` exists. `AutoAssignable` is false. `TeamColor` is `BrickColor.new("Really red")`. Every player currently in the server is on `Drillers`, and `player:GetAttribute("YardTeam")` is the string `Drillers`.

Invoke from the server command after Play. The team is created at boot, so the require cache does not matter:

```lua
require(game.ReplicatedStorage.GameTests.challenges["players-teams-chat"]).run(nil)
```

## Sketch

In `TeamService.start`, after Drillers is parented:

```lua
local spectators = Teams:FindFirstChild("Spectators")
if spectators == nil or not spectators:IsA("Team") then
	spectators = Instance.new("Team")
	spectators.Name = "Spectators"
end
spectators.TeamColor = BrickColor.new("Really red")
spectators.AutoAssignable = false
spectators.Parent = Teams

local function assign(player: Player)
	player.Team = team
	player:SetAttribute("YardTeam", team.Name)
end
```

Use that `assign` for `PlayerAdded` and for players already in the server. Do not set `AutoAssignable` true on Spectators, or a joiner can land there and fail `yard_team`.
