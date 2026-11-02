--!strict

-- Starts from m03-coins-count.
-- Level 3 check for the data model chapter.
-- default.project.json must map a Folder named Config directly under
-- ReplicatedStorage. Shared.Config stays the ModuleScript.
-- Stock has the module and does not have the folder.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

type ChallengeContext = {
	name: string?,
}

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
end

local function run(ctx: ChallengeContext?)
	if ctx ~= nil and typeof(ctx) ~= "table" then
		fail("data_model_config_folder", "ctx must be a table or nil")
		return
	end

	local folder = ReplicatedStorage:FindFirstChild("Config")
	if folder ~= nil and folder.ClassName == "Folder" and folder.Parent == ReplicatedStorage then
		pass("data_model_config_folder")
	else
		local describe = if folder == nil then "nil" else folder.ClassName
		fail(
			"data_model_config_folder",
			"ReplicatedStorage.Config is " .. describe .. ", expected a Folder sibling of Shared"
		)
	end

	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local moduleScript = shared and shared:FindFirstChild("Config")
	if moduleScript ~= nil and moduleScript:IsA("ModuleScript") then
		pass("data_model_shared_config")
	else
		fail("data_model_shared_config", "ReplicatedStorage.Shared.Config is not a ModuleScript")
	end
end

return {
	name = "data-model",
	milestone = "m03-coins-count",
	run = run,
}
