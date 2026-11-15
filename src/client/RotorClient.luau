--!strict

-- Spins the drone's rotors on this client. The drone is a rig: each rotor
-- hangs from the body on a joint, and a joint's Transform is the extra
-- turn on top of its rest pose. Animations set Transform for you; here a
-- script sets it every frame, before physics (RunService.PreSimulation).
-- Transform does not replicate, which is fine: a spinning blade is a look,
-- not a game rule, so each client spins its own copy.
--
-- Both kinds of joint work. The code-only drone and the uploaded Drone
-- model use Motor6D joints named Rotor<XX>Motor. A skinned drone rigged
-- in Blender has Bones named Rotor<XX> instead, and Bone.Transform works
-- the same way. A stunned drone's rotors slow down, and reduced motion
-- slows them too.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Accessibility = require(script.Parent.Accessibility)

local configModule = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
if not configModule:IsA("ModuleScript") then
	error("Shared.Config is not a ModuleScript")
end
local Config = require(configModule) :: {
	ROTOR_SPIN_SPEED: number,
	ROTOR_STUNNED_SPEED: number,
	ROTOR_REDUCED_SPEED: number,
}

local DRONE_TAG = "Drone"

type Rig = {
	joints: { Motor6D | Bone },
	angle: number,
}

local RotorClient = {}

local rigs: { [Instance]: Rig } = {}
local started = false

-- Radians per second for one drone. Stunned wins over reduced motion,
-- because a stunned drone should look stopped either way.
function RotorClient.speedFor(stunned: boolean, reducedMotion: boolean): number
	if stunned then
		return Config.ROTOR_STUNNED_SPEED
	end
	if reducedMotion then
		return Config.ROTOR_REDUCED_SPEED
	end
	return Config.ROTOR_SPIN_SPEED
end

local function isRotorJoint(instance: Instance): boolean
	if instance:IsA("Motor6D") then
		local part = instance.Part1
		return part ~= nil and string.sub(part.Name, 1, 5) == "Rotor"
	end
	if instance:IsA("Bone") then
		return string.sub(instance.Name, 1, 5) == "Rotor"
	end
	return false
end

local function findJoints(model: Instance): { Motor6D | Bone }
	local joints: { Motor6D | Bone } = {}
	for _, descendant in model:GetDescendants() do
		if isRotorJoint(descendant) then
			table.insert(joints, descendant :: Motor6D | Bone)
		end
	end
	return joints
end

local function isStunned(root: Instance): boolean
	local untilTime = root:GetAttribute("StunnedUntil")
	return typeof(untilTime) == "number" and workspace:GetServerTimeNow() < untilTime
end

local function step(dt: number)
	local seen: { [Instance]: boolean } = {}
	local reduced = Accessibility.reducedMotion()
	for _, root in CollectionService:GetTagged(DRONE_TAG) do
		local model = root.Parent
		if model ~= nil and root:IsDescendantOf(workspace) then
			seen[model] = true
			local rig = rigs[model]
			if rig == nil or #rig.joints == 0 then
				-- Parts can stream in after the model, so look again until
				-- the joints are there.
				rig = { joints = findJoints(model), angle = if rig then rig.angle else 0 }
				rigs[model] = rig
			end
			rig.angle = (rig.angle + RotorClient.speedFor(isStunned(root), reduced) * dt) % (2 * math.pi)
			for index, joint in rig.joints do
				-- Every other rotor turns the opposite way, like a real quad.
				local direction = if index % 2 == 0 then -1 else 1
				local turn = CFrame.Angles(0, rig.angle * direction, 0)
				-- Motor6D and Bone both have Transform, but the type checker
				-- cannot write to a union of two classes in one line.
				if joint:IsA("Motor6D") then
					joint.Transform = turn
				else
					-- selene: allow(if_same_then_else)
					joint.Transform = turn
				end
			end
		end
	end
	for model in rigs do
		if not seen[model] then
			rigs[model] = nil
		end
	end
end

function RotorClient.start()
	if started then
		return
	end
	started = true
	RunService.PreSimulation:Connect(step)
end

return RotorClient
