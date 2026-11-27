--!strict

-- A game pass is bought once and owned for good, so there is no receipt
-- to process. The server asks MarketplaceService whether the player owns
-- the pass, and writes the answer to the SpeedPass player attribute.
-- DataService.applySpeed reads that attribute and adds
-- Config.PASS_SPEED_BONUS. A client cannot set a server attribute, so a
-- client cannot give itself the pass.
--
-- Ownership is checked when the player joins. A purchase in this session
-- fires PromptGamePassPurchaseFinished on the server, which also updates
-- UserOwnsGamePassAsync's cache, so the check runs again then. The pass
-- id lives in Ids.luau; at 0 the pass is off and the prompt is refused.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(script.Parent.Remotes)
local DataService = require(script.Parent.DataService)

local Ids = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ids"))

local ATTRIBUTE = "SpeedPass"

local PassService = {}
PassService.deps = { "DataService", "Remotes" }

local started = false

function PassService.owns(player: Player): boolean
	return player:GetAttribute(ATTRIBUTE) == true
end

-- Asks Roblox and stores the answer. A failed web call leaves the old
-- answer in place, so a hiccup never takes the pass away mid-session.
function PassService.refresh(player: Player): boolean
	if Ids.SPEED_PASS_ID <= 0 then
		player:SetAttribute(ATTRIBUTE, false)
		return false
	end
	local ok, owned = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, Ids.SPEED_PASS_ID)
	end)
	if not ok then
		return PassService.owns(player)
	end
	if player.Parent ~= Players then
		return false
	end
	player:SetAttribute(ATTRIBUTE, owned == true)
	DataService.applySpeed(player)
	return owned == true
end

function PassService.prompt(player: Player)
	if Ids.SPEED_PASS_ID <= 0 then
		Remotes.fireClient("Feedback", player, "deny", "Speed Pass is off: set SPEED_PASS_ID")
		return
	end
	if PassService.owns(player) then
		Remotes.fireClient("Feedback", player, "deny", "Already owned")
		return
	end
	MarketplaceService:PromptGamePassPurchase(player, Ids.SPEED_PASS_ID)
end

function PassService.start()
	if started then
		return
	end
	started = true
	if Ids.SPEED_PASS_ID <= 0 then
		warn("[Ids] SPEED_PASS_ID is 0, so the Speed Pass is off. Set it in Ids.local.luau to sell it.")
	end

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Instance, gamePassId: number, wasPurchased: boolean)
			if not player:IsA("Player") or gamePassId ~= Ids.SPEED_PASS_ID or not wasPurchased then
				return
			end
			if PassService.refresh(player) then
				Remotes.fireClient("Feedback", player, "buy", "Speed Pass")
			end
		end
	)

	Players.PlayerAdded:Connect(function(player: Player)
		PassService.refresh(player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(PassService.refresh, player)
	end
end

return PassService
