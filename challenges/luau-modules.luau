--!strict

-- Starts from m06-drone-wrench.
-- Level 3 for the modules chapter.
-- Run during Play, server or client:
--   require(game.ReplicatedStorage.GameTests.challenges["luau-modules"]).run()
-- Reads an attribute the live Remotes.init wrote on the folder.
-- Not part of the default suite.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NAME = "luau_modules_remote_count"

local EXPECTED = { "RoundState", "Feedback", "ShopOpen", "ShopBuy", "Swing" }

type Ctx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
	player: Player?,
}

local function run(ctx: Ctx?)
	local function expect(name: string, ok: boolean, reason: string)
		if type(ctx) == "table" and ctx.expect then
			ctx.expect(name, ok, reason)
		elseif ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end

	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	if folder == nil or not folder:IsA("Folder") then
		expect(NAME, false, "ReplicatedStorage.Remotes is missing")
		return
	end
	local count = folder:GetAttribute("RemoteCount")
	local children = 0
	for _, child in folder:GetChildren() do
		if child:IsA("RemoteEvent") then
			children += 1
		end
	end
	if typeof(count) ~= "number" or count ~= children then
		expect(NAME, false, "RemoteCount is " .. tostring(count) .. ", RemoteEvent children are " .. tostring(children))
		return
	end
	if count < #EXPECTED then
		expect(NAME, false, "expected at least " .. tostring(#EXPECTED) .. " remotes")
		return
	end
	for _, remoteName in EXPECTED do
		local child = folder:FindFirstChild(remoteName)
		if child == nil or not child:IsA("RemoteEvent") then
			expect(NAME, false, remoteName .. " is not a RemoteEvent")
			return
		end
	end
	expect(NAME, true, "")
end

return {
	name = "luau-modules",
	milestone = "m06-drone-wrench",
	run = run,
}
