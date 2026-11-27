--!strict

-- The pure half of the Yard Zone plugin (plugins/YardZone). A designer
-- shapes zones as boxes in Studio; the plugin reads each box into a
-- BoxInput and calls these functions, which turn the boxes into rows for
-- data/zones.json, check them with the same ContentSchema the game
-- and CI use, and write the JSON text. Keeping this out of the plugin
-- script means a spec can prove that what the plugin exports passes the
-- validator, without Studio.

local ZoneValidator = require(script.Parent.ZoneValidator)

export type BoxInput = {
	id: string,
	label: string,
	landmark: boolean,
	position: Vector3,
	size: Vector3,
}

export type ZoneRow = {
	id: string,
	label: string,
	center: { number },
	size: { number },
	landmark: boolean,
}

local ZoneExport = {}

-- Positions and sizes snap to this many studs, so a nudged box does not
-- write 17 decimals into a file people review.
ZoneExport.SNAP = 0.5

local function snap(value: number): number
	return math.floor(value / ZoneExport.SNAP + 0.5) * ZoneExport.SNAP
end

-- Rows in file order: Yard (the whole yard) first, then by id.
function ZoneExport.rows(boxes: { BoxInput }): { ZoneRow }
	local rows: { ZoneRow } = {}
	for _, box in boxes do
		table.insert(rows, {
			id = box.id,
			label = box.label,
			center = { snap(box.position.X), snap(box.position.Y), snap(box.position.Z) },
			size = { snap(box.size.X), snap(box.size.Y), snap(box.size.Z) },
			landmark = box.landmark,
		})
	end
	table.sort(rows, function(a: ZoneRow, b: ZoneRow): boolean
		if (a.id == "Yard") ~= (b.id == "Yard") then
			return a.id == "Yard"
		end
		return a.id < b.id
	end)
	return rows
end

-- The schema's problems with these rows; empty means export is safe.
function ZoneExport.check(rows: { ZoneRow }): { string }
	return ZoneValidator.validateZones(rows)
end

local function number(value: number): string
	if value == math.floor(value) then
		return string.format("%d", value)
	end
	return string.format("%g", value)
end

local function vector(list: { number }): string
	return "[" .. number(list[1]) .. ", " .. number(list[2]) .. ", " .. number(list[3]) .. "]"
end

-- zones.json text in the file's style: one row per line, fields in a
-- fixed order, so a diff shows only the zones that changed.
function ZoneExport.toJson(rows: { ZoneRow }): string
	local lines = { "[" }
	for index, row in rows do
		local line = string.format(
			'  { "id": %q, "label": %q, "center": %s, "size": %s, "landmark": %s }%s',
			row.id,
			row.label,
			vector(row.center),
			vector(row.size),
			if row.landmark then "true" else "false",
			if index < #rows then "," else ""
		)
		table.insert(lines, line)
	end
	table.insert(lines, "]")
	return table.concat(lines, "\n") .. "\n"
end

return ZoneExport
