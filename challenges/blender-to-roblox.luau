--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for the Blender to Roblox lesson. Not part of the default suite.
-- You import your own coin mesh, put its id in Ids.local.luau, run
-- node scripts/gen-assets.mjs and rebuild the place. The stock game has no
-- ReplicatedStorage.Assets.Coin, so this fails until you do.
-- Run it from the server during Play, after the yard is built.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

type Expect = (name: string, ok: boolean, reason: string) -> ()
type ChallengeContext = { expect: Expect }

local function expectOf(ctx: ChallengeContext?): Expect
	if ctx ~= nil and type(ctx.expect) == "function" then
		return ctx.expect
	end
	return function(name: string, ok: boolean, reason: string)
		if ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end
end

local function coinMeshPart(): MeshPart?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local model = if assets ~= nil then assets:FindFirstChild("Coin") else nil
	if model == nil or not model:IsA("Model") then
		return nil
	end
	local part = model:FindFirstChild("Coin")
	if part ~= nil and part:IsA("MeshPart") then
		return part
	end
	return nil
end

local challenge = {
	name = "blender-to-roblox",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeContext?)
		local expect = expectOf(ctx)

		local part = coinMeshPart()
		local hasMesh = part ~= nil and part.MeshId ~= ""
		expect(
			"coin_template",
			hasMesh,
			"ReplicatedStorage.Assets.Coin needs a MeshPart named Coin with a MeshId. Set COIN_MESH_ID in Ids.local.luau, run node scripts/gen-assets.mjs and rebuild."
		)
		if part == nil then
			expect("coin_costume_flags", false, "No Coin MeshPart, so its flags were not read.")
		else
			local flagsOk = part.CollisionFidelity == Enum.CollisionFidelity.Box
				and not part.CanCollide
				and not part.CanTouch
			expect(
				"coin_costume_flags",
				flagsOk,
				"The coin visual should be a costume: CollisionFidelity Box, CanCollide off, CanTouch off. Got "
					.. tostring(part.CollisionFidelity)
					.. ", CanCollide "
					.. tostring(part.CanCollide)
					.. ", CanTouch "
					.. tostring(part.CanTouch)
			)
		end

		local uploaded = false
		local seen = 0
		for _, coin in CollectionService:GetTagged("Coin") do
			if coin:IsDescendantOf(workspace) then
				seen += 1
				local visual = coin:FindFirstChild("MeshVisual")
				if visual ~= nil and visual:IsA("Model") then
					uploaded = true
					break
				end
			end
		end
		local reason = if seen == 0
			then "No tagged coins in Workspace. Start Play and wait for the pads to spawn coins."
			else "The coins wear the neon stand-in Part, not your uploaded Model. Rebuild the place after gen-assets."
		expect("coin_visual_uploaded", uploaded, reason)
	end,
}

return challenge
