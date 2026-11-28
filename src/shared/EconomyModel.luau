--!strict

-- The Beacon Yard economy as numbers (m16). Sources are the coin pads,
-- the survival bonus and crawler bounties; sinks are the shield, the
-- wrench repairs charged after each drill, Speed and the upgrade tiers.
-- This module reads all of them from the data folder and feeds EconomySim
-- (the economy-design challenge's simulator), so a designer can change a
-- price in JSON and see, before shipping, whether each player type in
-- economy.json still ends 30 days inside its bands. The economy spec and
-- `lune run scripts/lune/economy-report` both run this.

local Config = require(script.Parent.Config)
local Content = require(script.Parent.Content)
local EconomySim = require(script.Parent.EconomySim)
local ProgressionCurves = require(script.Parent.ProgressionCurves)
local GeneratedTypes = require(script.Parent.GeneratedTypes)

export type Verdict = {
	archetype: string,
	result: EconomySim.SimResult,
	ok: boolean,
	reason: string,
}

local EconomyModel = {}

EconomyModel.DAYS = 30
-- Rebuilding the yard resets the upgrade tracks, and a player who keeps
-- playing buys them again: that loop is the sink for the players who earn
-- most. The simulation lets a player rebuild up to this many times. Cheap
-- tracks mean many passes, so a grinder in a double-coin event needs a high
-- number to keep something to buy.
EconomyModel.REBUILDS = 80

-- The coin cost of reaching `tier` on an upgrade track (tier 1 is the first purchase).
function EconomyModel.upgradeCost(track: GeneratedTypes.UpgradeRow, tier: number): number
	return math.floor(ProgressionCurves.stepCost(tier, track.base, track.growth, track.mode) + 0.5)
end

-- One pass through the upgrade tracks, cheapest first.
function EconomyModel.trackCosts(): { number }
	local costs = {}
	for _, track in Content.files().upgrades do
		for tier = 1, track.maxTier do
			table.insert(costs, EconomyModel.upgradeCost(track, tier))
		end
	end
	table.sort(costs)
	return costs
end

-- Every coin purchase in the order a player makes them: Speed once, then
-- the tracks, then the tracks again after each rebuild. EconomySim buys
-- them in this order. The rebuild's coin bonus is left out, so a grinder
-- earns a little more in the game than here.
function EconomyModel.purchases(rebuilds: number?): { number }
	local costs = { Content.price("Speed") }
	local pass = EconomyModel.trackCosts()
	for _ = 0, rebuilds or EconomyModel.REBUILDS do
		for _, cost in pass do
			table.insert(costs, cost)
		end
	end
	return costs
end

function EconomyModel.config(eventMultiplier: number?): EconomySim.EconomyConfig
	return {
		rates = {
			coinValue = Content.reward("CoinPickup").coins,
			survivalBonus = Content.reward("SurvivalBonus").coins,
			crawlerBounty = Content.enemy("Crawler").bounty,
			eventMultiplier = eventMultiplier or 1,
		},
		-- The Repair price once every WRENCH_REPAIR_EVERY drills (20 coins
		-- every 5 drills is 4 a drill on average).
		repairPerDrill = Content.price("Repair") / Config.WRENCH_REPAIR_EVERY,
		shieldPrice = Content.price("Shield"),
		upgrades = EconomyModel.purchases(),
	}
end

-- Simulates every player type in economy.json and checks its bands.
function EconomyModel.verdicts(days: number?, eventMultiplier: number?): { Verdict }
	local config = EconomyModel.config(eventMultiplier)
	local verdicts: { Verdict } = {}
	for _, row in Content.files().economy do
		local result = EconomySim.simulateDays({
			drills = row.drills,
			padsPerDrill = row.padsPerDrill,
			crawlersPerDrill = row.crawlersPerDrill,
			shieldsPerDay = row.shieldsPerDay,
		}, config, days or EconomyModel.DAYS)
		local ok, reason = EconomySim.inTargetBands(result, {
			minBalance = row.minBalance,
			maxBalance = row.maxBalance,
			minSinkRatio = row.minSinkRatio,
			maxUpkeepShare = row.maxUpkeepShare,
		})
		table.insert(verdicts, { archetype = row.id, result = result, ok = ok, reason = reason })
	end
	return verdicts
end

return EconomyModel
