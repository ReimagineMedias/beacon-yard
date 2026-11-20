--!strict

-- Starts from m06-drone-wrench.
-- Level 3 for the types chapter.
-- Run during Play on a published place, after DataService has started:
--   require(game.ReplicatedStorage.GameTests.challenges["oop-and-types"]).run()
-- Expects workspace.DataStoreOpen == true.
-- Not part of the default suite.

local NAME = "oop_datastore_open"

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

	local open = workspace:GetAttribute("DataStoreOpen")
	if open == true then
		expect(NAME, true, "")
		return
	end
	if open == nil then
		expect(NAME, false, "DataStoreOpen was never set. Record both pcall results in getStore")
		return
	end
	expect(
		NAME,
		false,
		"DataStoreOpen is " .. tostring(open) .. ". This place should open BeaconYard_v1 when Studio API access is on"
	)
end

return {
	name = "oop-and-types",
	milestone = "m06-drone-wrench",
	run = run,
}
