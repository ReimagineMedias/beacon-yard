--!strict

-- The one check for yard zones, shared by everything that writes or ships
-- them: the Yard Zone plugin before it exports, `lune run
-- scripts/lune/check-data` in CI, the game when it loads its content, and
-- the specs. It is ContentSchema's zones rules (fields, sizes above 0, a
-- Yard row, unique ids, every zone inside the Yard) under the name the
-- tooling lesson uses.

local ContentSchema = require(script.Parent.ContentSchema)

local ZoneValidator = {}

-- Every problem with a list of zone rows, as "zones[n].field: reason"
-- lines. An empty list means the zones are valid.
function ZoneValidator.validateZones(zones: { unknown }): { string }
	return ContentSchema.validate("zones", zones)
end

return ZoneValidator
