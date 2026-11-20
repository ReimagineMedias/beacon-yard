--!strict

-- Starts from m08-crawler.
-- Level 2 for the pathfinding chapter: material costs.
-- CrawlerBrain is pure, so run this from the server command bar:
--   require(game.ReplicatedStorage.GameTests.challenges["crawler-costs"]).run(nil)
-- The crawler's agent must treat Neon (the coin pads and glow strips) as
-- a last resort, not a wall: a high cost that is not math.huge. It must
-- prefer Metal (the walkway) with a cost under 1. Not part of the
-- default suite.

local ServerScriptService = game:GetService("ServerScriptService")

local NAME = "crawler_costs"

local function run(ctx: { expect: ((name: string, ok: boolean, reason: string) -> ())? }?)
	local function expect(name: string, ok: boolean, reason: string)
		if type(ctx) == "table" and ctx.expect then
			ctx.expect(name, ok, reason)
		elseif ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end

	local server = ServerScriptService:FindFirstChild("Server")
	local moduleScript = server and server:FindFirstChild("CrawlerBrain")
	if moduleScript == nil or not moduleScript:IsA("ModuleScript") then
		expect(NAME, false, "ServerScriptService.Server.CrawlerBrain is missing")
		return
	end
	local CrawlerBrain = require(moduleScript) :: { agentParams: () -> { [string]: unknown } }
	local params = CrawlerBrain.agentParams()
	local costs = params.Costs
	if typeof(costs) ~= "table" then
		expect(NAME, false, "agentParams() has no Costs table")
		return
	end
	local byMaterial = costs :: { [string]: unknown }
	local neon = byMaterial.Neon
	local metal = byMaterial.Metal
	if typeof(neon) ~= "number" or typeof(metal) ~= "number" then
		expect(NAME, false, "Costs needs a number for Neon and a number for Metal")
		return
	end
	if neon == math.huge then
		expect(NAME, false, "Neon is math.huge, which makes the pads walls. Use a high finite cost")
	elseif neon < 10 then
		expect(NAME, false, "Neon cost " .. tostring(neon) .. " is too low to be a last resort")
	elseif metal >= 1 or metal <= 0 then
		expect(NAME, false, "Metal cost " .. tostring(metal) .. " should be above 0 and below the default of 1")
	else
		expect(NAME, true, "")
	end
end

return {
	name = "crawler-costs",
	milestone = "m08-crawler",
	run = run,
}
