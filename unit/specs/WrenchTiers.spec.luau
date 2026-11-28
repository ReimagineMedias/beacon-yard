--!strict

-- No dead upgrade tiers: every Wrench tier must change how many hits a
-- drone or a crawler takes, or the player pays for a number that changes
-- nothing they can feel (the progression-design lesson's rule). Change the
-- wrench damage, an enemy's health or upgrades.json and this says whether
-- every tier still earns its price. It also checks that every track's
-- prices climb at a pace a player can follow, and that the top wrench
-- tier still leaves the drone needing more than one hit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Config = require(ReplicatedStorage.Shared.Config)
local Content = require(ReplicatedStorage.Shared.Content)
local EconomyModel = require(ReplicatedStorage.Shared.EconomyModel)
local ProgressionCurves = require(ReplicatedStorage.Shared.ProgressionCurves)
local WaveCurve = require(ReplicatedStorage.Shared.WaveCurve)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local function hits(damage: number): (number, number)
	return WaveCurve.hitsToKill(Content.enemy("Drone").maxHealth, damage),
		WaveCurve.hitsToKill(Content.enemy("Crawler").maxHealth, damage)
end

describe("Wrench tiers", function()
	it("each change hits-to-kill for the drone or the crawler", function()
		local wrench = Content.upgrade("Wrench")
		local lastDrone, lastCrawler = hits(Config.WRENCH_DAMAGE)
		for tier = 1, wrench.maxTier do
			local drone, crawler = hits(Config.WRENCH_DAMAGE + tier * wrench.effectPerTier)
			local changed = drone < lastDrone or crawler < lastCrawler
			expect(if changed then "tier " .. tier else "tier " .. tier .. " is a dead tier").toBe("tier " .. tier)
			lastDrone, lastCrawler = drone, crawler
		end
	end)

	it("keeps every upgrade track's price steps under 2.2 times the last", function()
		for _, track in Content.files().upgrades do
			local costs: { number } = {}
			for tier = 1, track.maxTier do
				table.insert(costs, EconomyModel.upgradeCost(track, tier))
			end
			local ok, badIndex = ProgressionCurves.checkPacing(costs, 2.2)
			expect(if ok then track.id .. " paces" else track.id .. " jumps at tier " .. tostring(badIndex)).toBe(
				track.id .. " paces"
			)
		end
	end)

	it("never lets the top wrench tier one-shot a drone", function()
		local wrench = Content.upgrade("Wrench")
		local top = Config.WRENCH_DAMAGE + wrench.maxTier * wrench.effectPerTier
		expect(top).toBeLessThan(Content.enemy("Drone").maxHealth)
	end)

	it("lets the Rebuild open at the top tier", function()
		expect(Content.prestige("Rebuild").requiredTier).toBe(Content.upgrade("Wrench").maxTier)
	end)
end)
