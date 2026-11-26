--!strict

-- Starts from m14-ship.
-- Learner file. Pure-Luau geometry and graph checks for a greybox
-- blockout, with no Roblox services. Do not edit prototype-and-blockout.luau.
--
--   EYE_HEIGHT = 4.5 (studs above the floor). Obstacles at or below this
--   height let players see the landmark over them.
--
--   segmentHitsBox(ax, az, bx, bz, box) returns true when the 2D segment
--   from (ax, az) to (bx, bz) intersects the axis-aligned box
--   { minX, maxX, minZ, maxZ } (inclusive of boundaries).
--
--   hasSightline(ax, az, bx, bz, obstacles) returns true when NO obstacle
--   with height > EYE_HEIGHT intersects the segment from (ax, az) to
--   (bx, bz).
--
--   isWalkableChoke(widthStuds, playerRadius) returns true when
--   widthStuds >= playerRadius * 4 (at least 8 studs for radius 2).
--
--   allZonesReachable(zones, links, startId) treats each link { a, b } as
--   undirected and returns true iff every zone id in zones can be reached
--   from startId (and startId itself is in zones).
--
--   validateBlockout(layout) checks four rules and returns
--   { ok = boolean, reasons = { string } }:
--     1. "blocked-sightline": hasSightline(spawn -> beacon) is false
--     2. "narrow-choke": any link has not isWalkableChoke(link.width, layout.playerRadius)
--     3. "unreachable-zone": not allZonesReachable(layout.zones, layout.links, layout.startZone)
--     4. "no-kiting-loop": #layout.zones >= 3 and #layout.links < #layout.zones
--   Push each failing reason once in that order; ok is #reasons == 0.

export type Obstacle = {
	name: string,
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number,
	height: number,
}

export type ZoneLink = {
	a: string,
	b: string,
	width: number,
}

export type BlockoutLayout = {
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

export type ValidationResult = {
	ok: boolean,
	reasons: { string },
}

local BlockoutCheck = {}

BlockoutCheck.EYE_HEIGHT = 4.5

function BlockoutCheck.segmentHitsBox(ax: number, az: number, bx: number, bz: number, box: Obstacle): boolean
	return false
end

function BlockoutCheck.hasSightline(ax: number, az: number, bx: number, bz: number, obstacles: { Obstacle }): boolean
	return true
end

function BlockoutCheck.isWalkableChoke(widthStuds: number, playerRadius: number): boolean
	return false
end

function BlockoutCheck.allZonesReachable(zones: { string }, links: { ZoneLink }, startId: string): boolean
	return false
end

function BlockoutCheck.validateBlockout(layout: BlockoutLayout): ValidationResult
	return { ok = false, reasons = {} }
end

return BlockoutCheck
