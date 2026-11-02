--!strict

-- A coin pays only from a server Touched handler, so a client cannot
-- grant itself currency. Touched fires many times for one visit (m02
-- printed every hit), so each coin keeps two guards: claimed stops a
-- second payout once anyone has taken it, and seen remembers which
-- players already touched it. After Config.COIN_RESPAWN_SECONDS the
-- server, not the client, spawns the next coin on that pad.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local DataService = require(script.Parent.DataService)

local CoinService = {}

local function playerFromHit(hit: BasePart): Player?
	local character = hit:FindFirstAncestorOfClass("Model")
	if not character then
		return nil
	end
	return Players:GetPlayerFromCharacter(character)
end

local function spawnCoin(pad: BasePart)
	local coin = Instance.new("Part")
	coin.Name = "Coin"
	coin.Shape = Enum.PartType.Ball
	coin.Anchored = true
	coin.CanCollide = false
	coin.CanTouch = true
	coin.Size = Vector3.new(1.6, 1.6, 1.6)
	coin.Color = Color3.fromRGB(255, 204, 64)
	coin.Material = Enum.Material.Neon
	coin.CFrame = pad.CFrame + Vector3.new(0, 2.2, 0)
	coin:SetAttribute("CoinValue", Config.COIN_VALUE)
	coin.Parent = pad
	CollectionService:AddTag(coin, "Coin")

	local claimed = false
	local seen: { [Player]: boolean } = {}

	coin.Touched:Connect(function(hit: BasePart)
		if claimed then
			return
		end
		local player = playerFromHit(hit)
		if not player then
			return
		end
		if seen[player] then
			return
		end
		seen[player] = true
		claimed = true

		local value = coin:GetAttribute("CoinValue")
		local amount = if typeof(value) == "number" then value else Config.COIN_VALUE
		DataService.addCoins(player, amount)
		coin:Destroy()

		-- Tests shorten the wait with this workspace attribute. The game
		-- never sets it, so Play uses the Config number.
		local delaySeconds = Config.COIN_RESPAWN_SECONDS
		local override = workspace:GetAttribute("TestCoinRespawnSeconds")
		if typeof(override) == "number" and override >= 0 then
			delaySeconds = override
		end
		task.delay(delaySeconds, function()
			if pad.Parent then
				spawnCoin(pad)
			end
		end)
	end)
end

function CoinService.start(pads: { BasePart })
	for _, pad in pads do
		spawnCoin(pad)
	end
end

return CoinService
