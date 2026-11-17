--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for the rigging lesson. Not part of the default suite.
-- You rig the drone in Blender, import it as a skinned MeshPart, save the
-- Model as assets/roblox/DroneRig.rbxmx (git-ignored, mapped to
-- ReplicatedStorage.Assets) and rebuild. The stock game has no DroneRig.
-- The test only reads the bone tree. It does not spin anything.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

type Expect = (name: string, ok: boolean, reason: string) -> ()
type ChallengeContext = { expect: Expect }

local ROTORS = { "RotorFL", "RotorFR", "RotorBL", "RotorBR" }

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

local function findBone(root: Instance, name: string): Bone?
	for _, descendant in root:GetDescendants() do
		if descendant.Name == name and descendant:IsA("Bone") then
			return descendant
		end
	end
	return nil
end

local challenge = {
	name = "blender-rigging",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeContext?)
		local expect = expectOf(ctx)
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local model = if assets ~= nil then assets:FindFirstChild("DroneRig") else nil

		local meshParts: { MeshPart } = {}
		if model ~= nil and model:IsA("Model") then
			for _, descendant in model:GetDescendants() do
				if descendant:IsA("MeshPart") then
					table.insert(meshParts, descendant)
				end
			end
		end
		local mesh = meshParts[1]
		local modelOk = #meshParts == 1 and mesh ~= nil and mesh.MeshId ~= ""
		expect(
			"rig_model",
			modelOk,
			"ReplicatedStorage.Assets.DroneRig should be a Model with exactly one MeshPart that has a MeshId. Found "
				.. #meshParts
				.. " MeshPart(s)."
		)
		if mesh == nil then
			expect("rig_bones", false, "No MeshPart, so no bones were read.")
			expect("rig_hierarchy", false, "No MeshPart, so the hierarchy was not read.")
			return
		end

		local body = findBone(mesh, "Body")
		local missing: { string } = {}
		if body == nil then
			table.insert(missing, "Body")
		end
		for _, name in ROTORS do
			if findBone(mesh, name) == nil then
				table.insert(missing, name)
			end
		end
		expect(
			"rig_bones",
			#missing == 0,
			"Missing Bone(s) inside the MeshPart: " .. table.concat(missing, ", ") .. ". Name bones in Blender."
		)

		local loose: { string } = {}
		for _, name in ROTORS do
			local bone = findBone(mesh, name)
			if bone == nil or body == nil or not bone:IsDescendantOf(body) then
				table.insert(loose, name)
			end
		end
		expect(
			"rig_hierarchy",
			#loose == 0,
			"These rotor Bones are not under the Body Bone: " .. table.concat(loose, ", ") .. ". Parent them to Body."
		)
	end,
}

return challenge
