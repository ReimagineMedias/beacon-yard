--!strict

-- Uploaded meshes belong to a Roblox account, so the repo does not ship
-- them. scripts/gen-assets.mjs writes the models from your ids in
-- Ids.local.luau into assets/roblox, and Rojo maps that folder to
-- ReplicatedStorage.Assets. template() hands back the model when it is
-- there. When it is not, it returns nil and warns once per model, and
-- the caller uses its plain stand-in instead.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AssetModels = {}

local warned: { [string]: boolean } = {}

function AssetModels.template(name: string): Model?
	local folder = ReplicatedStorage:FindFirstChild("Assets")
	local found = if folder ~= nil then folder:FindFirstChild(name) else nil
	if found ~= nil and found:IsA("Model") then
		return found
	end
	if not warned[name] then
		warned[name] = true
		warn(
			string.format(
				"[Ids] No %s model in ReplicatedStorage.Assets, so the %s uses a plain stand-in. Set its mesh ids in Ids.local.luau and run node scripts/gen-assets.mjs.",
				name,
				string.lower(name)
			)
		)
	end
	return nil
end

return AssetModels
