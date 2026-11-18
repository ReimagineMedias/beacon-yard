--!strict

-- Starts from m03-coins-count, the first tag that maps challenges/ into the place.
-- Level 3 check for the setup lessons. Not part of the default suite.
-- You create src/shared/SetupCheck.luau on disk and let Rojo sync it.
-- The module must return { synced = true, tools = { ... } } naming the four
-- tools rokit.toml pins. Stock has no SetupCheck, so this fails until the
-- file is on disk and Rojo is connected. Runs from the command bar in edit
-- mode.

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

local function has(list: { any }, value: string): boolean
	for _, item in list do
		if item == value then
			return true
		end
	end
	return false
end

local function run(ctx: ChallengeContext?)
	if ctx ~= nil and typeof(ctx) ~= "table" then
		fail("setup_synced", "ctx must be a table or nil")
		return
	end

	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local module = if shared then shared:FindFirstChild("SetupCheck") else nil
	if module == nil or not module:IsA("ModuleScript") then
		fail(
			"setup_synced",
			"ReplicatedStorage.Shared.SetupCheck is missing. Save the file and check Rojo is connected."
		)
		return
	end

	local ok, result = pcall(require, module)
	if not ok or typeof(result) ~= "table" or result.synced ~= true then
		fail("setup_synced", "SetupCheck must return a table with synced = true")
		return
	end
	pass("setup_synced")

	local tools = result.tools
	if typeof(tools) ~= "table" then
		fail("setup_tools", "SetupCheck.tools must be a list of tool names")
		return
	end
	local missing = {}
	for _, name in { "rojo", "stylua", "selene", "wally" } do
		if not has(tools, name) then
			table.insert(missing, name)
		end
	end
	if #missing == 0 then
		pass("setup_tools")
	else
		fail("setup_tools", "tools is missing " .. table.concat(missing, ", "))
	end
end

return {
	name = "setup",
	milestone = "m03-coins-count",
	run = run,
}
