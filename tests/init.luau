--!strict

-- The m00 smoke test. It only checks that Rojo built the place: the yard
-- folder and its baseplate exist and the baseplate is anchored. Press
-- Play, then run this from the command bar:
--   require(game.ReplicatedStorage.GameTests)()
-- Each check prints TEST PASS <name> or TEST FAIL <name>: <reason>.

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
end

local function run()
	local yard = workspace:FindFirstChild("Yard")
	local base = if yard then yard:FindFirstChild("Base") else nil
	if base ~= nil and base:IsA("BasePart") and base.Anchored then
		pass("baseplate")
	else
		fail("baseplate", "Workspace.Yard.Base is missing or not anchored")
	end
	print("TEST SUITE DONE")
end

return run
