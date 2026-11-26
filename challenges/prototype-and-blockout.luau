--!strict

-- Starts from m14-ship.
-- Level 3 check for the prototype-and-blockout lesson: sightline, choke
-- width, reachability and kiting-loop checks in work/blockout_check.luau.
-- Pure Luau, no Roblox services. Not part of the default suite.

type Obstacle = {
	name: string,
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number,
	height: number,
}

type ZoneLink = {
	a: string,
	b: string,
	width: number,
}

type BlockoutLayout = {
	spawnX: number,
	spawnZ: number,
	beaconX: number,
	beaconZ: number,
	playerRadius: number,
	startZone: string,
	zones: { string },
	links: { ZoneLink },
	obstacles: { Obstacle },
}

type ValidationResult = {
	ok: boolean,
	reasons: { string },
}

local BlockoutCheck = require(script.Parent:WaitForChild("work"):WaitForChild("blockout_check")) :: {
	EYE_HEIGHT: number,
	segmentHitsBox: (ax: number, az: number, bx: number, bz: number, box: Obstacle) -> boolean,
	hasSightline: (ax: number, az: number, bx: number, bz: number, obstacles: { Obstacle }) -> boolean,
	isWalkableChoke: (widthStuds: number, playerRadius: number) -> boolean,
	allZonesReachable: (zones: { string }, links: { ZoneLink }, startId: string) -> boolean,
	validateBlockout: (layout: BlockoutLayout) -> ValidationResult,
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

local function hasReason(list: { string }, target: string): boolean
	return table.find(list, target) ~= nil
end

return {
	name = "prototype-and-blockout",
	milestone = "m14-ship",
	run = function(ctx: ChallengeCtx?)
		local scrapStack1: Obstacle = {
			name = "ScrapStack1",
			minX = -12,
			maxX = 0,
			minZ = -9.25,
			maxZ = -6.75,
			height = 4,
		}
		local offAxisWall: Obstacle = {
			name = "OffAxisWall",
			minX = -18,
			maxX = -14,
			minZ = 8,
			maxZ = 14,
			height = 10,
		}
		local blockingWall: Obstacle = {
			name = "BlockingWall",
			minX = -16,
			maxX = -12,
			minZ = -3,
			maxZ = 3,
			height = 9,
		}
		local lowCover: Obstacle = {
			name = "LowCover",
			minX = -16,
			maxX = -12,
			minZ = -3,
			maxZ = 3,
			height = 4,
		}

		expect(
			ctx,
			"segment_hits_blocker",
			BlockoutCheck.segmentHitsBox(-30, 0, 0, 0, blockingWall) == true,
			"segment from (-30,0) to (0,0) crosses BlockingWall"
		)
		expect(
			ctx,
			"segment_misses_off_axis",
			BlockoutCheck.segmentHitsBox(-30, 0, 0, 0, offAxisWall) == false,
			"wall at z=8..14 does not touch segment along z=0"
		)

		expect(
			ctx,
			"sightline_clear_over_low_cover",
			BlockoutCheck.hasSightline(-30, 0, 0, 0, { scrapStack1, lowCover, offAxisWall }) == true,
			"4-stud cover is below EYE_HEIGHT and off-axis wall misses the ray"
		)
		expect(
			ctx,
			"sightline_blocked_by_tall_wall",
			BlockoutCheck.hasSightline(-30, 0, 0, 0, { scrapStack1, blockingWall }) == false,
			"9-stud wall on z=0 blocks the sightline to the beacon"
		)

		expect(
			ctx,
			"choke_pass_8",
			BlockoutCheck.isWalkableChoke(8, 2) == true,
			"8 studs equals 4x a 2-stud player radius"
		)
		expect(
			ctx,
			"choke_reject_5",
			BlockoutCheck.isWalkableChoke(5, 2) == false,
			"5 studs is tighter than 4x a 2-stud player radius"
		)

		local threeZones = { "WestApron", "CentralYard", "NorthVault" }
		local loopedLinks: { ZoneLink } = {
			{ a = "WestApron", b = "CentralYard", width = 16 },
			{ a = "CentralYard", b = "NorthVault", width = 16 },
			{ a = "NorthVault", b = "WestApron", width = 10 },
		}
		local brokenLinks: { ZoneLink } = {
			{ a = "WestApron", b = "CentralYard", width = 16 },
		}
		expect(
			ctx,
			"reachable_all",
			BlockoutCheck.allZonesReachable(threeZones, loopedLinks, "WestApron") == true,
			"all three zones are connected"
		)
		expect(
			ctx,
			"reachable_isolated",
			BlockoutCheck.allZonesReachable(threeZones, brokenLinks, "WestApron") == false,
			"NorthVault has no link and must fail reachability"
		)

		local goodLayout: BlockoutLayout = {
			spawnX = -60,
			spawnZ = 0,
			beaconX = 0,
			beaconZ = 0,
			playerRadius = 2,
			startZone = "WestApron",
			zones = threeZones,
			links = loopedLinks,
			obstacles = { scrapStack1, lowCover, offAxisWall },
		}
		local goodResult = BlockoutCheck.validateBlockout(goodLayout)
		expect(
			ctx,
			"validate_good_layout",
			goodResult.ok == true and #goodResult.reasons == 0,
			"valid three-zone loop layout should pass with 0 reasons"
		)

		local badLayout: BlockoutLayout = {
			spawnX = -60,
			spawnZ = 0,
			beaconX = 0,
			beaconZ = 0,
			playerRadius = 2,
			startZone = "WestApron",
			zones = threeZones,
			links = {
				{ a = "WestApron", b = "CentralYard", width = 5 },
			},
			obstacles = { blockingWall },
		}
		local badResult = BlockoutCheck.validateBlockout(badLayout)
		expect(
			ctx,
			"validate_catches_all_four",
			badResult.ok == false
				and hasReason(badResult.reasons, "blocked-sightline")
				and hasReason(badResult.reasons, "narrow-choke")
				and hasReason(badResult.reasons, "unreachable-zone")
				and hasReason(badResult.reasons, "no-kiting-loop"),
			"bad layout must report blocked-sightline, narrow-choke, unreachable-zone and no-kiting-loop"
		)
	end,
}
