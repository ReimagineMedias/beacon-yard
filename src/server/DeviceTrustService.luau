--!strict

-- Applies DeviceTrust's policy to a real player. In Studio every device
-- reports Pending, so the gate opens there: a playtest must not be locked
-- out of the feature it is testing. A published server reads
-- Player.DeviceTrustLevel, which starts at Pending and changes once.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DeviceTrust = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DeviceTrust"))

local DeviceTrustService = {}

-- True when this player's device may use feature now.
function DeviceTrustService.allows(player: Player, feature: string): boolean
	if RunService:IsStudio() then
		return true
	end
	-- The type definitions pinned in rokit.toml predate DeviceTrustLevel,
	-- and an engine without it must not break the caller: read it in pcall.
	local ok, level = pcall(function(): EnumItem
		return ((player :: unknown) :: { DeviceTrustLevel: EnumItem }).DeviceTrustLevel
	end)
	return ok and DeviceTrust.allowFeature(level.Name, feature)
end

return DeviceTrustService
