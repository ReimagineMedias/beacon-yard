--!strict

-- Starts from m03-coins-count, the first tag that maps challenges/ into the place.
-- Level 3 check for the setup lessons. Not part of the default suite.
-- You create src/shared/SetupCheck.luau on disk and let Rojo sync it.
-- The module must return { synced = true, tools = { ... } } naming the five
-- tools rokit.toml pins. Stock has no SetupCheck, so this fails until the
-- file is on disk and Rojo is connected. Run via RunGameTests:Invoke("setup")
-- during Play (or require and run directly from the command bar in edit mode).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

type ChallengeContext = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
	name: string?,
}

local function has(list: { any }, value: string): boolean
	for _, item in list do
		if item == value then
			return true
		end
	end
	return false
end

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
		expect("setup_synced", false, "ctx must be a table or nil")
		return
	end

	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local module = if shared then shared:FindFirstChild("SetupCheck") else nil
	if module == nil or not module:IsA("ModuleScript") then
		expect(
			"setup_synced",
			false,
			"ReplicatedStorage.Shared.SetupCheck is missing. Save the file and check Rojo is connected."
		)
		return
	end

	local ok, result = pcall(require, module)
	if not ok or typeof(result) ~= "table" or result.synced ~= true then
		expect("setup_synced", false, "SetupCheck must return a table with synced = true")
		return
	end
	expect("setup_synced", true, "")

	local tools = result.tools
	if typeof(tools) ~= "table" then
		expect("setup_tools", false, "SetupCheck.tools must be a list of tool names")
		return
	end
	local missing = {}
	for _, name in { "rojo", "stylua", "selene", "wally", "luau-lsp" } do
		if not has(tools, name) then
			table.insert(missing, name)
		end
	end
	if #missing == 0 then
		expect("setup_tools", true, "")
	else
		expect("setup_tools", false, "tools is missing " .. table.concat(missing, ", "))
	end
end

return {
	name = "setup",
	milestone = "m03-coins-count",
	run = run,
}
