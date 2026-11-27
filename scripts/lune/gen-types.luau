--!nocheck
-- Old name for `lune run scripts/check-data --write`, which rewrites
-- src/shared/GeneratedTypes.luau and then checks the data.
--
-- Usage (from the repo root): lune run scripts/lune/gen-types

local process = require("@lune/process")

local result = process.exec("lune", { "run", "scripts/check-data", "--write" }, { stdio = "inherit" })
process.exit(result.code)
