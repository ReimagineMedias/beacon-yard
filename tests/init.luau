--!strict

-- The smoke test for the hand-placed yard. It only reads the place: the
-- baseplate, the five wall pieces, the two gate pieces and the spawn must
-- exist and be anchored, and Pad1 must carry the CoinPad tag. Press
-- Play, then run this from the command bar:
--   require(game.ReplicatedStorage.GameTests)()
-- Each check prints TEST PASS <name> or TEST FAIL <name>: <reason>.

local CollectionService = game:GetService("CollectionService")

local PARTS = {
	"Base",
	"WallSouth",
	"WallEast",
	"WallWest",
	"WallNorthLeft",
	"WallNorthRight",
	"GateLeft",
	"GateRight",
	"Spawn",
}

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
end

local function run()
	local yard = workspace:FindFirstChild("Yard")
	if yard == nil then
		fail("yard_parts", "Workspace.Yard is missing")
		print("TEST SUITE DONE")
		return
	end

	local missing: { string } = {}
	for _, name in PARTS do
		local part = yard:FindFirstChild(name)
		if part == nil or not part:IsA("BasePart") or not part.Anchored then
			table.insert(missing, name)
		end
	end
	if #missing == 0 then
		pass("yard_parts")
	else
		fail("yard_parts", "missing or unanchored: " .. table.concat(missing, ", "))
	end

	local spawn = yard:FindFirstChild("Spawn")
	if spawn ~= nil and spawn:IsA("SpawnLocation") then
		pass("spawn_location")
	else
		fail("spawn_location", "Workspace.Yard.Spawn is not a SpawnLocation")
	end

	local pads = yard:FindFirstChild("CoinPads")
	local pad = if pads then pads:FindFirstChild("Pad1") else nil
	if pad ~= nil and pad:IsA("BasePart") and CollectionService:HasTag(pad, "CoinPad") then
		pass("coin_pad")
	else
		fail("coin_pad", "Workspace.Yard.CoinPads.Pad1 is missing or has no CoinPad tag")
	end

	print("TEST SUITE DONE")
end

return run
