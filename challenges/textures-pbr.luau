--!strict

-- Starts from m13-art-pass.
-- Level 3 check for the PBR textures lesson. Not part of the default suite.
-- You add a fifth MaterialVariant, beacon_yard_corrugated, from a CC0 set and
-- use it on the yard. The stock game has no such variant, so this fails until
-- you do. Run it from the server during Play, after the yard is built.
-- MaterialVariant maps need plugin security to read, so the test checks the
-- name, the base material, the tile size and that a yard part wears it.

local MaterialService = game:GetService("MaterialService")

type Expect = (name: string, ok: boolean, reason: string) -> ()
type ChallengeContext = { expect: Expect }

local VARIANT = "beacon_yard_corrugated"
-- Selene's Roblox standard library predates this enum item, so look it up by name.
local CORRUGATED = Enum.Material:FromName("CorrugatedPlate")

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

local challenge = {
	name = "textures-pbr",
	milestone = "m13-art-pass",
	run = function(ctx: ChallengeContext?)
		local expect = expectOf(ctx)

		local found = MaterialService:FindFirstChild(VARIANT)
		local variant = if found ~= nil and found:IsA("MaterialVariant") then found else nil
		expect(
			"variant_present",
			variant ~= nil,
			"MaterialService has no MaterialVariant named "
				.. VARIANT
				.. ". Add the template, set your ids in Ids.local.luau, run node scripts/gen-assets.mjs and rebuild the place."
		)
		if variant == nil then
			expect("variant_base", false, "No variant, so its base material was not read.")
			expect("variant_applied", false, "No variant, so no part can wear it.")
			return
		end

		local baseOk = variant.BaseMaterial == CORRUGATED and variant.StudsPerTile > 0
		expect(
			"variant_base",
			baseOk,
			"BaseMaterial should be CorrugatedPlate and StudsPerTile above 0. Got "
				.. tostring(variant.BaseMaterial)
				.. " and "
				.. tostring(variant.StudsPerTile)
		)

		local yard = workspace:FindFirstChild("Yard")
		local worn = 0
		if yard ~= nil then
			for _, descendant in yard:GetDescendants() do
				if descendant:IsA("BasePart") and descendant.MaterialVariant == VARIANT then
					worn += 1
				end
			end
		end
		local reason = if yard == nil
			then "Workspace.Yard is missing. Start Play and wait for MapBuilder."
			else "No part under Workspace.Yard uses MaterialVariant "
				.. VARIANT
				.. ". Add a WorldLook slot and apply it in MapBuilder."
		expect("variant_applied", worn > 0, reason)
	end,
}

return challenge
