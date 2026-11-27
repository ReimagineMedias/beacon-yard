--!strict
-- PolicyService is a live-ops check, not a shop change. The call is per
-- player and can fail in Studio. When ArePaidRandomItemsRestricted comes
-- back as a boolean it is stored on the player; otherwise the attribute
-- stays unset. A failure never throws.
-- https://create.roblox.com/docs/en-us/production/monetization

local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")

local PolicyProbe = {}
PolicyProbe.deps = {}

local ATTRIBUTE = "PolicyArePaidRandomItemsRestricted"

local function probe(player: Player)
	local ok, info = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)
	if not ok or typeof(info) ~= "table" then
		return
	end
	local restricted = (info :: { ArePaidRandomItemsRestricted: boolean? }).ArePaidRandomItemsRestricted
	if typeof(restricted) ~= "boolean" then
		return
	end
	pcall(player.SetAttribute, player, ATTRIBUTE, restricted)
end

function PolicyProbe.start()
	local function onPlayer(player: Player)
		task.spawn(probe, player)
	end

	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return PolicyProbe
