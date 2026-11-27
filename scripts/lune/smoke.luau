--!nocheck
-- Runs tasks/smoke.luau outside Roblox, in the pretend DataModel the specs
-- use. The same file runs on Roblox as a Luau execution task in CI.
--
-- Usage (from the repo root): lune run scripts/lune/smoke

local process = require("@lune/process")

local DataModel = require("./lib/datamodel")

DataModel.mount(".", {})
local ok, err = pcall(DataModel.requirePath, "tasks/smoke.luau", "smoke")
if not ok then
	print("smoke: " .. tostring(err))
	process.exit(1)
end
