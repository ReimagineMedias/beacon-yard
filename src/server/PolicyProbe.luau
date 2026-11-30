--!strict
-- PolicyService is a live-ops check, not a shop change. The call is per
-- player and can fail in Studio. When ArePaidRandomItemsRestricted or
-- IsPaidItemTradingAllowed comes back as a boolean it is stored on the
-- player (the exchange reads the second); otherwise the attribute stays
-- unset. A failure never throws.
-- https://create.roblox.com/docs/en-us/production/monetization

local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")

local PolicyProbe = {}
PolicyProbe.deps = {}

local ATTRIBUTE = "PolicyArePaidRandomItemsRestricted"
local TRADING_ATTRIBUTE = "PolicyIsPaidItemTradingAllowed"

local function probe(player: Player)
	local ok, info = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)
	if not ok or typeof(info) ~= "table" then
		return
	end
	local fields = info :: { ArePaidRandomItemsRestricted: boolean?, IsPaidItemTradingAllowed: boolean? }
	if typeof(fields.ArePaidRandomItemsRestricted) == "boolean" then
		pcall(player.SetAttribute, player, ATTRIBUTE, fields.ArePaidRandomItemsRestricted)
	end
	if typeof(fields.IsPaidItemTradingAllowed) == "boolean" then
		pcall(player.SetAttribute, player, TRADING_ATTRIBUTE, fields.IsPaidItemTradingAllowed)
	end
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
