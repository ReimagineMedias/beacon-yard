--!strict

-- Starts from m03-coins-count.
-- Level 3 check for the data model chapter.
-- default.project.json must map a Folder named Config directly under
-- ReplicatedStorage. Shared.Config stays the ModuleScript.
-- Stock has the module and does not have the folder.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

type ChallengeContext = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
	name: string?,
}

local function run(ctx: ChallengeContext?)
	local function expect(name: string, ok: boolean, reason: string)
		if type(ctx) == "table" and ctx.expect then
			ctx.expect(name, ok, reason)
		elseif ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end

	if ctx ~= nil and typeof(ctx) ~= "table" then
		expect("data_model_config_folder", false, "ctx must be a table or nil")
		return
	end

	local folder = ReplicatedStorage:FindFirstChild("Config")
	if folder ~= nil and folder.ClassName == "Folder" and folder.Parent == ReplicatedStorage then
		expect("data_model_config_folder", true, "")
	else
		local describe = if folder == nil then "nil" else folder.ClassName
		expect(
			"data_model_config_folder",
			false,
			"ReplicatedStorage.Config is " .. describe .. ", expected a Folder sibling of Shared"
		)
	end

	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local moduleScript = shared and shared:FindFirstChild("Config")
	if moduleScript ~= nil and moduleScript:IsA("ModuleScript") then
		expect("data_model_shared_config", true, "")
	else
		expect("data_model_shared_config", false, "ReplicatedStorage.Shared.Config is not a ModuleScript")
	end
end

return {
	name = "data-model",
	milestone = "m03-coins-count",
	run = run,
}
