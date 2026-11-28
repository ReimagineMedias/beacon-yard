--!strict

-- The yard's greybox as data (m16, the prototype-and-blockout lesson).
-- MapBuilder builds the floors, walls and cover listed here, so a designer
-- changes a room's size, a choke's width or a cover stack in one table,
-- and BlockoutCheck (ZoneLayout.spec) proves the layout still plays before
-- anyone opens Studio. Three zones:
--
--   CentralYard  the original 88 by 88 yard (MapBuilder's own walls)
--   WestApron    a loading apron west of the yard (x -72 to -46), where
--                players spawn at (-60, 3, 0) looking straight through a
--                16-stud west doorway at the beacon
--   NorthVault   a scrap vault north of the yard (z 46 to 86), entered
--                through the 16-stud north gate that opens during a drill,
--                and left through a 10-stud flank passage down into the
--                apron, which closes a loop to kite the drone around
--
-- Every box is axis aligned. Floors and walls are { minX, maxX, minZ, maxZ }
-- plus a height for walls; cover has a height too, and anything taller
-- than BlockoutCheck.EYE_HEIGHT (4.5) blocks sight. Greybox colours by
-- role: neutral floor, slate walls, copper low cover, charcoal tall cover.

local BlockoutCheck = require(script.Parent.BlockoutCheck)

export type Zone = {
	id: string,
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number,
	-- Built by MapBuilder's original code, not from this table.
	existing: boolean,
}

export type Box = {
	name: string,
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number,
	height: number,
}

local ZoneLayout = {}

ZoneLayout.PLAYER_RADIUS = 2
ZoneLayout.SPAWN = Vector3.new(-60, 3, 0)
ZoneLayout.BEACON = Vector3.new(0, 0, 0)
ZoneLayout.START_ZONE = "WestApron"
ZoneLayout.WALL_HEIGHT = 10

ZoneLayout.zones = {
	{ id = "WestApron", minX = -72, maxX = -46, minZ = -16, maxZ = 46, existing = false },
	{ id = "CentralYard", minX = -44, maxX = 44, minZ = -44, maxZ = 44, existing = true },
	{ id = "NorthVault", minX = -72, maxX = 24, minZ = 46, maxZ = 86, existing = false },
} :: { Zone }

-- Passages between zones, with their open width in studs.
ZoneLayout.links = {
	{ a = "WestApron", b = "CentralYard", width = 16 },
	{ a = "CentralYard", b = "NorthVault", width = 16 },
	{ a = "NorthVault", b = "WestApron", width = 10 },
} :: { BlockoutCheck.ZoneLink }

-- New floor slabs. They stop where the original 96 by 96 base ends, so no
-- two floors overlap.
ZoneLayout.floors = {
	{ name = "WestApronFloor", minX = -74, maxX = -48, minZ = -18, maxZ = 48, height = 1 },
	{ name = "NorthVaultFloor", minX = -74, maxX = 26, minZ = 48, maxZ = 88, height = 1 },
} :: { Box }

-- New walls, 2 studs thick. The apron's east side is the yard's west wall,
-- which MapBuilder splits around the 16-stud doorway (z -8 to 8).
ZoneLayout.walls = {
	{ name = "ApronWestWall", minX = -74, maxX = -72, minZ = -18, maxZ = 88, height = 10 },
	{ name = "ApronSouthWall", minX = -72, maxX = -46, minZ = -18, maxZ = -16, height = 10 },
	-- Between apron and vault, with the 10-stud flank passage at x -64 to -54.
	{ name = "FlankWallWest", minX = -72, maxX = -64, minZ = 46, maxZ = 48, height = 10 },
	{ name = "FlankWallEast", minX = -54, maxX = -46, minZ = 46, maxZ = 48, height = 10 },
	{ name = "VaultNorthWall", minX = -74, maxX = 26, minZ = 86, maxZ = 88, height = 10 },
	{ name = "VaultEastWall", minX = 24, maxX = 26, minZ = 46, maxZ = 88, height = 10 },
} :: { Box }

-- New cover: low stacks to fight around, tall ones to break sight lines,
-- none on the spawn-to-beacon line.
ZoneLayout.obstacles = {
	{ name = "ApronCrate", minX = -66, maxX = -62, minZ = 10, maxZ = 14, height = 3 },
	{ name = "ApronPillar", minX = -56, maxX = -52, minZ = 28, maxZ = 32, height = 8 },
	{ name = "VaultStackTall", minX = -20, maxX = -10, minZ = 60, maxZ = 64, height = 6 },
	{ name = "VaultStackLow", minX = 0, maxX = 6, minZ = 70, maxZ = 80, height = 4 },
	{ name = "VaultCrate", minX = -50, maxX = -44, minZ = 64, maxZ = 68, height = 3 },
} :: { Box }

-- Cover MapBuilder already builds in the yard, for the sightline check.
ZoneLayout.existingObstacles = {
	{ name = "ScrapStack1", minX = -12, maxX = 0, minZ = -9.25, maxZ = -6.75, height = 4 },
	{ name = "ScrapStack2", minX = 14.75, maxX = 17.25, minZ = -10, maxZ = 2, height = 4 },
} :: { Box }

-- The layout in BlockoutCheck's shape, with every obstacle.
function ZoneLayout.blockout(): BlockoutCheck.BlockoutLayout
	local zones = {}
	for _, zone in ZoneLayout.zones do
		table.insert(zones, zone.id)
	end
	local obstacles: { BlockoutCheck.Obstacle } = {}
	for _, list in { ZoneLayout.existingObstacles, ZoneLayout.obstacles } do
		for _, box in list do
			table.insert(obstacles, box)
		end
	end
	return {
		spawnX = ZoneLayout.SPAWN.X,
		spawnZ = ZoneLayout.SPAWN.Z,
		beaconX = ZoneLayout.BEACON.X,
		beaconZ = ZoneLayout.BEACON.Z,
		playerRadius = ZoneLayout.PLAYER_RADIUS,
		startZone = ZoneLayout.START_ZONE,
		zones = zones,
		links = ZoneLayout.links,
		obstacles = obstacles,
	}
end

-- A box's centre and size for a Part whose top sits at `top`.
function ZoneLayout.partFor(box: Box, top: number): (Vector3, Vector3)
	local size = Vector3.new(box.maxX - box.minX, box.height, box.maxZ - box.minZ)
	local center = Vector3.new((box.minX + box.maxX) / 2, top - box.height / 2, (box.minZ + box.maxZ) / 2)
	return center, size
end

return ZoneLayout
