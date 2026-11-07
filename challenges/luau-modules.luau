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
	player: Player?,
}

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
end

local function run(_ctx: Ctx?)
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	if folder == nil or not folder:IsA("Folder") then
		fail(NAME, "ReplicatedStorage.Remotes is missing")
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
		fail(NAME, "RemoteCount is " .. tostring(count) .. ", RemoteEvent children are " .. tostring(children))
		return
	end
	if count < #EXPECTED then
		fail(NAME, "expected at least " .. tostring(#EXPECTED) .. " remotes")
		return
	end
	for _, remoteName in EXPECTED do
		local child = folder:FindFirstChild(remoteName)
		if child == nil or not child:IsA("RemoteEvent") then
			fail(NAME, remoteName .. " is not a RemoteEvent")
			return
		end
	end
	pass(NAME)
end

return {
	name = "luau-modules",
	milestone = "m06-drone-wrench",
	run = run,
}
