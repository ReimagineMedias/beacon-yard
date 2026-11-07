--!strict

-- Starts from m06-drone-wrench.
-- Level 3 for the types chapter.
-- Run during Play on a published place, after DataService has started:
--   require(game.ReplicatedStorage.GameTests.challenges["oop-and-types"]).run()
-- Expects workspace.DataStoreOpen == true.
-- Not part of the default suite.

local NAME = "oop_datastore_open"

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
	local open = workspace:GetAttribute("DataStoreOpen")
	if open == true then
		pass(NAME)
		return
	end
	if open == nil then
		fail(NAME, "DataStoreOpen was never set. Record both pcall results in getStore")
		return
	end
	fail(
		NAME,
		"DataStoreOpen is " .. tostring(open) .. ". This place should open BeaconYard_v1 when Studio API access is on"
	)
end

return {
	name = "oop-and-types",
	milestone = "m06-drone-wrench",
	run = run,
}
