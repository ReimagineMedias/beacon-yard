--!nocheck
-- Reads every JSON file in src/shared/data for scripts/check-data.

local fs = require("@lune/fs")
local serde = require("@lune/serde")

local DataModel = require("./datamodel")

local Content = {}

Content.DIR = "src/shared/data"
Content.TYPES = "src/shared/GeneratedTypes.luau"

function Content.schema()
	DataModel.mount(".", {})
	return DataModel.shared("ContentSchema")
end

-- Returns files (name -> decoded JSON) and a list of files that are not
-- valid JSON.
function Content.read(): ({ [string]: unknown }, { string })
	local files = {}
	local broken = {}
	for _, entry in fs.readDir(Content.DIR) do
		local name = string.match(entry, "^(.-)%.json$")
		if name then
			local ok, decoded = pcall(serde.decode, "json", fs.readFile(Content.DIR .. "/" .. entry))
			if ok then
				files[name] = decoded
			else
				table.insert(broken, entry .. ": not valid JSON (" .. tostring(decoded) .. ")")
			end
		end
	end
	return files, broken
end

return Content
