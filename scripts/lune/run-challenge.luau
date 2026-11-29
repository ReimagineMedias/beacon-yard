--!nocheck
-- Runs one pure challenge test against a learner file on a laptop, with no
-- Studio. A pure test reads work/<name>.luau; this puts the file you name in
-- its place and prints one line per check.
--
-- Usage (from the repo root), no "--" before the arguments:
--   lune run scripts/lune/run-challenge <challenge> <work name> [learner file]
-- For example, the Track C red team against your ledger:
--   lune run scripts/lune/run-challenge track-c-redteam exchange_ledger
-- The learner file defaults to challenges/work/<work name>.luau. Give a path
-- to try another file (a finished solution, a copy with one change). The exit
-- code is 1 when any check fails.

local process = require("@lune/process")

local DataModel = require("./lib/datamodel")

local challengeName, workName, learnerPath = process.args[1], process.args[2], process.args[3]
if challengeName == nil or workName == nil then
	print("usage: lune run scripts/lune/run-challenge <challenge> <work name> [learner file]")
	process.exit(2)
end
learnerPath = learnerPath or ("challenges/work/" .. workName .. ".luau")

DataModel.mount(".", {})
local work = DataModel.folder("challenges/.run-" .. challengeName, "work", {
	[workName] = DataModel.module(learnerPath, workName),
})
local folder = DataModel.folder("challenges/.run-root-" .. challengeName, "challenges", { work = work })
local challenge = DataModel.require(DataModel.module("challenges/" .. challengeName .. ".luau", challengeName, folder))

local failed = 0
local ran, err = pcall(challenge.run, {
	expect = function(name, good, reason)
		print((if good then "ok   " else "FAIL ") .. name .. (if good then "" else ": " .. tostring(reason)))
		if not good then
			failed += 1
		end
	end,
})
if not ran then
	print("FAIL error: " .. tostring(err))
	failed += 1
end
if failed > 0 then
	process.exit(1)
end
