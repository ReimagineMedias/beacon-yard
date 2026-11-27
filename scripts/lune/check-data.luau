--!nocheck
-- Old name for scripts/check-data.luau, kept so callers that still use it
-- keep working. It runs the new script and passes the exit code on.
--
-- Usage (from the repo root): lune run scripts/lune/check-data

local process = require("@lune/process")

local args = { "run", "scripts/check-data" }
for _, arg in process.args do
	table.insert(args, arg)
end
local result = process.exec("lune", args, { stdio = "inherit" })
process.exit(result.code)
