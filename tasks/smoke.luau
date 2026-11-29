--!strict

-- The smoke test: contract checks on the game's data and wire formats (the
-- boot graph has its own check, scripts/lune/check-boot), and
-- a soak of 200 join and leave cycles through the per-player Scope that
-- must leave nothing behind. It runs two ways:
--
--   on Roblox, as an Open Cloud Luau execution task against the published
--   test place (the luau-execution CI job: run-luau-tests.mjs with
--   --script tasks/smoke.luau --pass-line "SMOKE DONE");
--   on a laptop or CI runner, with `lune run scripts/lune/smoke`.
--
-- A task does not start the game's scripts, so this checks modules, not a
-- running server. Every check prints TEST PASS or TEST FAIL; the last line
-- is SMOKE DONE or SMOKE FAILED, and a failure also errors the task.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")

local Content = require(Shared:WaitForChild("Content"))
local ContentSchema = require(Shared:WaitForChild("ContentSchema"))
local DronePacket = require(Shared:WaitForChild("DronePacket"))
local EconomyModel = require(Shared:WaitForChild("EconomyModel"))
local Scope = require(Shared:WaitForChild("Scope"))
local SeasonPlan = require(Shared:WaitForChild("SeasonPlan"))

local failed = 0

local function check(name: string, ok: boolean, reason: string)
	if ok then
		print("TEST PASS " .. name)
	else
		failed += 1
		print("TEST FAIL " .. name .. ": " .. reason)
	end
end

-- Contracts: the data the game ships and the wire format.
local problems = ContentSchema.validateAll((Content.files() :: unknown) :: { [string]: unknown })
check("content_valid", #problems == 0, table.concat(problems, "; "))

local drone = { id = 1, x = 12.5, y = 4, z = -30.25, yaw = 90, stunned = true }
local seq, drones = DronePacket.unpack(DronePacket.pack(7, { drone }))
local back = drones[1]
check(
	"drone_packet",
	seq == 7 and back ~= nil and math.abs(back.x - drone.x) <= DronePacket.STEP and back.stunned,
	"the packet did not round-trip"
)

local bad = {}
for _, verdict in EconomyModel.verdicts() do
	if not verdict.ok then
		table.insert(bad, verdict.archetype .. " " .. verdict.reason)
	end
end
check("economy_bands", #bad == 0, table.concat(bad, ", "))
check("season_calendar", #SeasonPlan.problems(Content.files().season) == 0, "season.json has problems")

-- Soak: 200 players join and leave. Each join writes into a tracked table
-- and adds a cleanup item; afterwards every table is empty, every item ran.
local scope = Scope.new()
local perPlayer = scope:track("soak.perPlayer", {})
local cleaned = 0
for index = 1, 200 do
	local key = { id = index }
	perPlayer[key] = index
	scope:join(key):add(function()
		cleaned += 1
	end)
	scope:leave(key)
end
local leaks = scope:leaks()
local left = 0
for _, count in leaks do
	left += count
end
check("soak_join_leave", cleaned == 200 and left == 0, string.format("cleaned %d, %d entries left", cleaned, left))

if failed > 0 then
	print(string.format("SMOKE FAILED: %d checks failed", failed))
	error("smoke checks failed")
end
print("SMOKE DONE")
return true
