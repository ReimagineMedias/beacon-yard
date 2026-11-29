--!strict

-- A coin pays only from a server Touched handler. The client never
-- grants currency, and a local touch script would be ignored here.
-- Touched can fire many times for one contact, so each player is
-- debounced for the life of that coin. The server also checks that the
-- character is really near the coin before it pays, then tells only that
-- player's client what happened through the Feedback remote. After
-- Config.COIN_RESPAWN_SECONDS the server, not the client, spawns the
-- next coin. What you see is a costume on an invisible touch part: your
-- uploaded coin mesh when Assets has one, a MeshForge stand-in otherwise.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local AssetModels = require(Shared:WaitForChild("AssetModels"))
local MeshForge = require(Shared:WaitForChild("MeshForge"))

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local Remotes = require(script.Parent.Remotes)
local GameEvents = require(script.Parent.GameEvents)
local UpgradeService = require(script.Parent.UpgradeService)
local SeasonService = require(script.Parent.SeasonService)

local CoinService = {}
CoinService.deps = {
	"Analytics",
	"DataService",
	"FlagService",
	"MapBuilder",
	"Remotes",
	"SeasonService",
	"UpgradeService",
}

local function playerFromHit(hit: BasePart): Player?
	local character = hit:FindFirstAncestorOfClass("Model")
	if not character then
		return nil
	end
	return Players:GetPlayerFromCharacter(character)
end

local function quietChildren(root: BasePart)
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CanCollide = false
			descendant.CanTouch = false
		end
	end
end

-- Your uploaded coin is a Model in ReplicatedStorage.Assets. The pad's
-- touch part stays the gameplay object. MeshForge is only the fallback.
local function attachUploaded(parent: BasePart, assetName: string): boolean
	local template = AssetModels.template(assetName)
	if template == nil then
		return false
	end
	local visual = template:Clone()
	visual.Name = "MeshVisual"
	visual.Parent = parent
	local primary = visual.PrimaryPart
	if primary == nil then
		local found = visual:FindFirstChildWhichIsA("BasePart", true)
		if found ~= nil and found:IsA("BasePart") then
			primary = found
		end
	end
	if primary == nil then
		visual:Destroy()
		return false
	end
	local delta = parent.CFrame * primary.CFrame:Inverse()
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CFrame = delta * descendant.CFrame
		end
	end
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = parent.Anchored
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.CanQuery = false
			descendant.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = parent
			weld.Part1 = descendant
			weld.Parent = descendant
		end
	end
	return true
end

local function spawnCoin(pad: BasePart)
	local coin = Instance.new("Part")
	coin.Name = "Coin"
	coin.Anchored = true
	coin.CanCollide = false
	coin.CanTouch = true
	coin.Transparency = 1
	coin.Size = Vector3.new(1.6, 1.6, 1.6)
	coin.CFrame = pad.CFrame + Vector3.new(0, 2.2, 0)
	coin:SetAttribute("CoinValue", Config.COIN_VALUE)
	coin.Parent = pad
	CollectionService:AddTag(coin, "Coin")
	if not attachUploaded(coin, "Coin") then
		MeshForge.attach(coin, "Coin")
	end
	quietChildren(coin)

	local claimed = false
	local seen: { [Player]: boolean } = {}

	local function onTouched(hit: BasePart)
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
		-- A touch is only a hint. Check the character's root is close
		-- enough to the coin before paying.
		local character = player.Character
		local rootPart = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if rootPart == nil or not rootPart:IsA("BasePart") then
			return
		end
		if (rootPart.Position - coin.Position).Magnitude > 12 then
			return
		end
		seen[player] = true
		claimed = true

		local value = coin:GetAttribute("CoinValue")
		local base = if typeof(value) == "number" then value else Config.COIN_VALUE
		-- The Scrap Rush event multiplies every pickup. It is 1 when off.
		-- Each rebuild of the yard (m16) adds a lasting bonus on top.
		-- From m17 a Scrap Rush beat of the season pays too (never stacked
		-- with the manual flag: SeasonService takes the higher).
		local amount = math.floor(base * SeasonService.coinMultiplier() * UpgradeService.coinBonus(player) + 0.5)
		-- What the event added on top, for the post-event review (m17).
		local bonus = amount - math.floor(base * UpgradeService.coinBonus(player) + 0.5)
		if bonus > 0 then
			Analytics.log(player, "event_coin_bonus", bonus)
		end
		local balance = DataService.addCoins(player, amount)
		Analytics.coinSource(player, amount, balance, Enum.AnalyticsEconomyTransactionType.Gameplay.Name, "CoinPickup")
		Analytics.onboarding(player, "FirstCoin")
		GameEvents.fire(player, "coin")
		Remotes.fireClient("Feedback", player, "coin", string.format("+%d", amount))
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
	end

	coin.Touched:Connect(function(hit: BasePart)
		debug.profilebegin("CoinService")
		onTouched(hit)
		debug.profileend()
	end)
end

function CoinService.start(deps: { MapBuilder: { handles: () -> { pads: { BasePart } } } })
	for _, pad in deps.MapBuilder.handles().pads do
		spawnCoin(pad)
	end
end

return CoinService
