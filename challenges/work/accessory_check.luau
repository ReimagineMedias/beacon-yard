--!strict

-- Starts from m06-drone-wrench.
-- Learner file. UGC and avatar items: a pre-upload check for an Accessory,
-- written from the layered and rigid accessory specifications. problems()
-- returns one line per broken rule and an empty list for a good accessory.
-- Rules: a MeshPart named Handle; a WrapLayer on layered clothing types; the
-- body attachment the type needs (tops BodyFrontAttachment, bottoms
-- WaistCenterAttachment); Material Plastic; Transparency 0; no scripts and
-- no extra parts. Do not edit ugc-avatars.luau.

local AccessoryCheck = {}

function AccessoryCheck.problems(accessory: Instance): { string }
	local problems: { string } = {}
	if not accessory:IsA("Accessory") then
		table.insert(problems, "not an Accessory")
		return problems
	end
	if accessory:FindFirstChild("Handle") == nil then
		table.insert(problems, "no Handle")
	end
	return problems
end

return AccessoryCheck
