# Bonus coin reference

Starts from `m06-drone-wrench`.

Leave the six pad coins on `spawnCoin`. Add a second function and call it from `CoinService.start`.

The bonus part:

- Name `BonusCoin`, parent `Workspace.Yard`
- Tag `BonusCoin` only. Do not add the `Coin` tag.
- Attribute `CoinValue` = 15
- Anchored, `CanCollide` false, `CanTouch` true
- Position around `0, 3, 8`, so it is more than 12 studs from every pad
- Same guard order as `spawnCoin`: claimed, player, seen, root, then distance 12, then the two writes
- Respawn 8 seconds, or `workspace.TestBonusRespawnSeconds` when that attribute is a number `>= 0`
- Do not read `TestCoinRespawnSeconds` in this function

```lua
local BONUS_VALUE = 15
local BONUS_RESPAWN_SECONDS = 8

local function spawnBonus(yard: Instance)
	local coin = Instance.new("Part")
	coin.Name = "BonusCoin"
	coin.Anchored = true
	coin.CanCollide = false
	coin.CanTouch = true
	coin.Transparency = 1
	coin.Size = Vector3.new(1.6, 1.6, 1.6)
	coin.CFrame = CFrame.new(0, 3, 8)
	coin:SetAttribute("CoinValue", BONUS_VALUE)
	coin.Parent = yard
	CollectionService:AddTag(coin, "BonusCoin")

	local claimed = false
	local seen: { [Player]: boolean } = {}

	coin.Touched:Connect(function(hit: BasePart)
		if claimed then
			return
		end
		local player = playerFromHit(hit)
		if not player or seen[player] then
			return
		end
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

		DataService.addCoins(player, BONUS_VALUE)
		Remotes.fireClient("Feedback", player, "coin", "+15")
		coin:Destroy()

		local delaySeconds = BONUS_RESPAWN_SECONDS
		local override = workspace:GetAttribute("TestBonusRespawnSeconds")
		if typeof(override) == "number" and override >= 0 then
			delaySeconds = override
		end
		task.delay(delaySeconds, function()
			if yard.Parent then
				spawnBonus(yard)
			end
		end)
	end)
end

function CoinService.start(pads: { BasePart })
	for _, pad in pads do
		spawnCoin(pad)
	end
	local padsFolder = pads[1] and pads[1].Parent
	local yard = padsFolder and padsFolder.Parent
	if yard then
		spawnBonus(yard)
	end
end
```

`COIN_VALUE` stays 5. Pad coins keep using `TestCoinRespawnSeconds`.

Run `challenges/coins.luau` on the server during Play. It sets the bonus delay to 0.4 and the pad delay to 3, collects the bonus, expects +15 and a fast respawn, then collects a pad coin and expects it to still be gone 0.8 seconds later.
