--!strict

-- Which named zone of the yard a position is in. The zones are boxes in
-- data/zones.json (the Yard Zone plugin edits them). Boxes may
-- overlap: the smallest box that holds the point wins, so a small zone
-- such as the Shop sits inside the big Yard box. Pure, so the specs and
-- the plugin use it without a server.

local Zones = {}

export type Box = {
	id: string,
	center: { number },
	size: { number },
}

function Zones.contains(box: Box, position: Vector3): boolean
	local c = box.center
	local s = box.size
	return math.abs(position.X - c[1]) <= s[1] / 2
		and math.abs(position.Y - c[2]) <= s[2] / 2
		and math.abs(position.Z - c[3]) <= s[3] / 2
end

local function volume(box: Box): number
	return box.size[1] * box.size[2] * box.size[3]
end

-- The id of the smallest zone that contains position, or nil outside all.
function Zones.at<T>(zones: { T }, position: Vector3): string?
	local best: Box? = nil
	for _, zone in zones do
		local box = (zone :: unknown) :: Box
		if Zones.contains(box, position) and (best == nil or volume(box) < volume(best)) then
			best = box
		end
	end
	return if best ~= nil then best.id else nil
end

return Zones
