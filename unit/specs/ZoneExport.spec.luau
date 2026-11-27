--!strict

-- What the Yard Zone plugin exports: snapped, ordered, valid, and written
-- in the same style as zones.json.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local ZoneExport = require(ReplicatedStorage.Shared.ZoneExport)
local ZoneValidator = require(ReplicatedStorage.Shared.ZoneValidator)
local Content = require(ReplicatedStorage.Shared.Content)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local function box(id: string, position: Vector3, size: Vector3): ZoneExport.BoxInput
	return { id = id, label = id, landmark = false, position = position, size = size }
end

describe("ZoneExport", function()
	it("snaps to half studs and puts Yard first", function()
		local rows = ZoneExport.rows({
			box("Shop", Vector3.new(28.26, 4.1, 27.74), Vector3.new(16, 8, 16)),
			box("Yard", Vector3.new(0, 6, 0), Vector3.new(96, 12, 96)),
		})
		expect(rows[1].id).toBe("Yard")
		expect(rows[2].center).toEqual({ 28.5, 4, 27.5 })
	end)

	it("exports rows the content validator accepts", function()
		local rows = ZoneExport.rows({ box("Yard", Vector3.zero, Vector3.new(96, 12, 96)) })
		expect(ZoneExport.check(rows)).toEqual({})
	end)

	it("refuses a flattened box and a missing Yard", function()
		local errors = ZoneExport.check(ZoneExport.rows({ box("Pit", Vector3.zero, Vector3.new(4, 0.1, 4)) }))
		expect(errors).toContain("zones[1].size: every component must be above 0")
		expect(errors).toContain("zones: the game needs a row with id Yard")
	end)

	it("refuses a zone that reaches outside the Yard", function()
		local rows = ZoneExport.rows({
			box("Yard", Vector3.new(0, 6, 0), Vector3.new(96, 12, 96)),
			box("Far", Vector3.new(60, 4, 0), Vector3.new(8, 8, 8)),
		})
		expect(ZoneValidator.validateZones(rows)).toEqual({ "zones[2]: Far reaches outside the Yard" })
	end)

	it("writes one row per line in the file's style", function()
		local rows = ZoneExport.rows({ box("Yard", Vector3.new(0, 6, 0), Vector3.new(96, 12, 96)) })
		rows[1].label = "The yard"
		expect(ZoneExport.toJson(rows)).toBe(
			'[\n  { "id": "Yard", "label": "The yard", "center": [0, 6, 0], "size": [96, 12, 96], "landmark": false }\n]\n'
		)
	end)

	it("round-trips the shipped zones", function()
		local boxes: { ZoneExport.BoxInput } = {}
		for _, zone in Content.zones() do
			table.insert(boxes, {
				id = zone.id,
				label = zone.label,
				landmark = zone.landmark,
				position = Vector3.new(zone.center[1], zone.center[2], zone.center[3]),
				size = Vector3.new(zone.size[1], zone.size[2], zone.size[3]),
			})
		end
		local rows = ZoneExport.rows(boxes)
		expect(ZoneExport.check(rows)).toEqual({})
		expect(#rows).toBe(#Content.zones())
	end)
end)
