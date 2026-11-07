--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for the 15-coin BonusCoin.
-- Moves the live character and reads tags. Run it on the server
-- during Play, from the server script's require cache.
-- Not part of the default suite.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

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

local function waitFor(seconds: number, predicate: () -> boolean): boolean
	local deadline = os.clock() + seconds
	while os.clock() < deadline do
		if predicate() then
			return true
		end
		task.wait(0.05)
	end
	return predicate()
end

local function coinValue(player: Player): number
	local stats = player:FindFirstChild("leaderstats")
	local coins = stats and stats:FindFirstChild("Coins")
	if coins and coins:IsA("IntValue") then
		return coins.Value
	end
	return -1
end

local function place(player: Player, cf: CFrame)
	local character = player.Character
	if character then
		character:PivotTo(cf)
	end
end

local function bonusCoins(): { BasePart }
	local found: { BasePart } = {}
	for _, instance in CollectionService:GetTagged("BonusCoin") do
		if instance:IsA("BasePart") then
			table.insert(found, instance)
		end
	end
	return found
end

type ChallengeContext = {
	player: Player?,
	expect: ((string, boolean, string) -> ())?,
	waitFor: ((number, () -> boolean) -> boolean)?,
}

local function run(ctx: ChallengeContext?)
	local check = if ctx and ctx.expect then ctx.expect else expect
	local pause = if ctx and ctx.waitFor then ctx.waitFor else waitFor
	local player = if ctx and ctx.player then ctx.player else Players:GetPlayers()[1]
	if player == nil then
		check("bonus_tagged", false, "no player")
		return
	end

	local tagged = bonusCoins()
	local bonus = tagged[1]
	local yard = workspace:FindFirstChild("Yard")
	local taggedOk = bonus ~= nil
		and #tagged == 1
		and bonus:GetAttribute("CoinValue") == 15
		and not CollectionService:HasTag(bonus, "Coin")
		and bonus.Parent == yard
	check(
		"bonus_tagged",
		taggedOk,
		if bonus
			then string.format(
				"count=%d value=%s parent=%s",
				#tagged,
				tostring(bonus:GetAttribute("CoinValue")),
				bonus.Parent and bonus.Parent.Name or "nil"
			)
			else "no BonusCoin tag"
	)
	if not taggedOk or bonus == nil then
		return
	end

	workspace:SetAttribute("TestBonusRespawnSeconds", 0.4)
	workspace:SetAttribute("TestCoinRespawnSeconds", 3)

	local before = coinValue(player)
	place(player, CFrame.new(bonus.Position + Vector3.new(0, 3, 0)))
	task.wait(0.1)
	place(player, CFrame.new(bonus.Position))
	local paid = pause(2, function()
		return coinValue(player) >= before + 15
	end)
	check(
		"bonus_pay",
		paid and coinValue(player) == before + 15,
		string.format("coins %d -> %d, wanted +15", before, coinValue(player))
	)
	place(player, CFrame.new(0, 8, -30))

	local oldBonus = bonus
	local respawned = pause(1.5, function()
		if oldBonus.Parent ~= nil then
			return false
		end
		local again = bonusCoins()
		return #again == 1 and again[1] ~= oldBonus
	end)
	check("bonus_respawn", respawned, "BonusCoin did not return within 1.5s of TestBonusRespawnSeconds 0.4")

	local pads = yard and yard:FindFirstChild("CoinPads")
	local pad: Instance? = nil
	local padCoin: BasePart? = nil
	if pads then
		for _, child in pads:GetChildren() do
			local coin = child:FindFirstChild("Coin")
			if coin and coin:IsA("BasePart") then
				pad = child
				padCoin = coin
				break
			end
		end
	end
	if pad == nil or padCoin == nil then
		check("pad_respawn_separate", false, "no pad coin to compare")
	else
		local watched = padCoin
		place(player, CFrame.new(watched.Position))
		local gone = pause(2, function()
			return watched.Parent == nil
		end)
		place(player, CFrame.new(0, 8, -30))
		task.wait(0.8)
		local stillGone = pad:FindFirstChild("Coin") == nil
		check("pad_respawn_separate", gone and stillGone, "pad coin respawned on the bonus timer, or it never left")
	end

	workspace:SetAttribute("TestBonusRespawnSeconds", nil)
	workspace:SetAttribute("TestCoinRespawnSeconds", nil)
end

return {
	name = "coins bonus coin",
	milestone = "m06-drone-wrench",
	run = run,
}
