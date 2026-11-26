--!strict

-- Starts from m14-ship.
-- Level 3 check for the big worlds lesson. Not part of the default suite.
-- It reads the learner file work/relevance.luau: which players should
-- receive one drone's snapshots in a three-zone yard. Zone ids match the
-- prototype-and-blockout challenge. Pure Vector3 maths and tables, so it
-- runs from the command bar in Edit or Play.

type ZoneLink = { a: string, b: string, width: number }
type Viewer = { id: number, position: Vector3, zone: string }
type Entity = { position: Vector3, zone: string }

type Relevance = {
	ENTER_RANGE: number,
	LEAVE_RANGE: number,
	zonesTouch: (links: { ZoneLink }, a: string, b: string) -> boolean,
	recipients: (
		entity: Entity,
		viewers: { Viewer },
		links: { ZoneLink },
		current: { [number]: boolean }
	) -> { [number]: boolean },
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local function expect(ctx: ChallengeCtx?, name: string, ok: boolean, reason: string)
	if ctx ~= nil and ctx.expect ~= nil then
		ctx.expect(name, ok, reason)
		return
	end
	if ok then
		print("TEST PASS " .. name)
	else
		print("TEST FAIL " .. name .. ": " .. reason)
	end
end

local function sameSet(a: { [number]: boolean }, ids: { number }): boolean
	local want: { [number]: boolean } = {}
	for _, id in ids do
		want[id] = true
	end
	for id, on in a do
		if on and not want[id] then
			return false
		end
	end
	for id in want do
		if not a[id] then
			return false
		end
	end
	return true
end

local function check(R: Relevance, ctx: ChallengeCtx?)
	-- WestApron and NorthVault both join CentralYard, but not each other.
	local links: { ZoneLink } = {
		{ a = "WestApron", b = "CentralYard", width = 12 },
		{ a = "CentralYard", b = "NorthVault", width = 10 },
	}

	expect(ctx, "touch_same", R.zonesTouch(links, "CentralYard", "CentralYard"), "a zone touches itself")
	expect(ctx, "touch_link", R.zonesTouch(links, "WestApron", "CentralYard"), "WestApron links to CentralYard")
	expect(
		ctx,
		"touch_reverse",
		R.zonesTouch(links, "CentralYard", "WestApron"),
		"links are undirected: CentralYard touches WestApron too"
	)
	expect(
		ctx,
		"touch_none",
		not R.zonesTouch(links, "WestApron", "NorthVault"),
		"WestApron and NorthVault have no link between them"
	)

	local drone: Entity = { position = Vector3.new(0, 4, 0), zone = "CentralYard" }
	local viewers: { Viewer } = {
		{ id = 1, position = Vector3.new(30, 3, 0), zone = "CentralYard" }, -- 30 studs, same zone
		{ id = 2, position = Vector3.new(-100, 3, 0), zone = "WestApron" }, -- 100, linked zone
		{ id = 3, position = Vector3.new(0, 3, 130), zone = "NorthVault" }, -- 130, linked, between ranges
		{ id = 4, position = Vector3.new(0, 3, 150), zone = "NorthVault" }, -- 150, beyond leave range
		{ id = 5, position = Vector3.new(10, 103, 0), zone = "CentralYard" }, -- 10 flat, 100 up
	}
	local fresh = R.recipients(drone, viewers, links, {})
	expect(
		ctx,
		"fresh_set",
		sameSet(fresh, { 1, 2, 5 }),
		"with nobody in the set yet, players 1, 2 and 5 are within ENTER_RANGE in a touching zone"
	)
	expect(
		ctx,
		"flat_distance",
		fresh[5] == true,
		"height does not count: player 5 is 10 studs away on the ground plan"
	)
	expect(
		ctx,
		"enter_needs_120",
		not fresh[3],
		"player 3 is 130 studs away and was not receiving, so they do not start"
	)

	local kept = R.recipients(drone, viewers, links, { [1] = true, [3] = true, [4] = true })
	expect(
		ctx,
		"hysteresis_keep",
		kept[3] == true,
		"player 3 was receiving and is within LEAVE_RANGE (140), so they keep it"
	)
	expect(ctx, "leave_beyond_140", not kept[4], "player 4 is 150 studs away, beyond LEAVE_RANGE, so they stop")

	local current = { [2] = true }
	R.recipients(drone, viewers, links, current)
	expect(ctx, "no_mutation", current[2] == true and current[1] == nil, "recipients must not change the current set")

	-- A drone in WestApron is never sent to someone in NorthVault, however close.
	local westDrone: Entity = { position = Vector3.new(-60, 4, 60), zone = "WestApron" }
	local vault: { Viewer } = {
		{ id = 7, position = Vector3.new(-50, 3, 70), zone = "NorthVault" },
		{ id = 8, position = Vector3.new(-40, 3, 40), zone = "CentralYard" },
	}
	local zoned = R.recipients(westDrone, vault, links, { [7] = true })
	expect(
		ctx,
		"zone_blocks",
		not zoned[7] and zoned[8] == true,
		"a NorthVault player 14 studs away must not receive a WestApron drone; the CentralYard player must"
	)
	expect(ctx, "empty", next(R.recipients(drone, {}, links, {})) == nil, "no viewers means an empty set")
end

local function run(ctx: ChallengeCtx?)
	local work = script.Parent:WaitForChild("work"):WaitForChild("relevance")
	local R = require(work) :: Relevance
	check(R, ctx)
	print("TEST SUITE DONE")
end

return {
	name = "big-worlds",
	milestone = "m14-ship",
	run = run,
	check = check,
}
