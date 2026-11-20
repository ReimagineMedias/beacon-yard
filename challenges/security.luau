--!strict

-- Starts from m06-drone-wrench.
-- Level 3 for the security chapter.
-- Run during Play on the client command bar:
--   require(game.ReplicatedStorage.GameTests.challenges.security).run()
-- Fires ShopBuy "Speed" twice with no wait. The live server must deny
-- one of them with the text "Too fast", and coins must not fall by more
-- than one Speed purchase. Not part of the default suite.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAME = "security_shop_rate"

type Ctx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
	player: Player?,
}

local function coinsOf(player: Player): number
	local stats = player:FindFirstChild("leaderstats")
	local coins = stats and stats:FindFirstChild("Coins")
	if coins ~= nil and coins:IsA("IntValue") then
		return coins.Value
	end
	return -1
end

local function run(ctx: Ctx?)
	local function expect(name: string, ok: boolean, reason: string)
		if type(ctx) == "table" and ctx.expect then
			ctx.expect(name, ok, reason)
		elseif ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end

	if not RunService:IsClient() then
		expect(NAME, false, "run this on the client so FireServer hits the live ShopService")
		return
	end
	local player = if ctx ~= nil and ctx.player ~= nil then ctx.player else Players.LocalPlayer
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	if folder == nil then
		expect(NAME, false, "ReplicatedStorage.Remotes is missing")
		return
	end
	local shop = folder:FindFirstChild("ShopBuy")
	local feedback = folder:FindFirstChild("Feedback")
	if shop == nil or not shop:IsA("RemoteEvent") or feedback == nil or not feedback:IsA("RemoteEvent") then
		expect(NAME, false, "ShopBuy or Feedback is missing")
		return
	end

	local before = coinsOf(player)
	local tooFast = 0
	local speedBuys = 0
	local connection = feedback.OnClientEvent:Connect(function(kind: unknown, text: unknown)
		if kind == "deny" and text == "Too fast" then
			tooFast += 1
		elseif kind == "buy" and text == "Speed" then
			speedBuys += 1
		end
	end)

	shop:FireServer("Speed")
	shop:FireServer("Speed")
	task.wait(0.75)
	connection:Disconnect()

	local after = coinsOf(player)
	local drop = before - after
	if tooFast < 1 then
		expect(
			NAME,
			false,
			"no Feedback deny with text Too fast. tooFast=" .. tostring(tooFast) .. " speedBuys=" .. tostring(speedBuys)
		)
		return
	end
	if speedBuys > 1 then
		expect(NAME, false, "Speed was granted " .. tostring(speedBuys) .. " times")
		return
	end
	if drop > 25 then
		expect(NAME, false, "coins fell by " .. tostring(drop) .. ", which is more than one Speed purchase")
		return
	end
	expect(NAME, true, "")
end

return {
	name = "security",
	milestone = "m06-drone-wrench",
	run = run,
}
