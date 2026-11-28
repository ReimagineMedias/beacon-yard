--!nocheck
-- Prints the time-to-kill table and the wave curve from the data files: how
-- many wrench hits and how many seconds each enemy takes at every wrench
-- tier, and each wave's drones, crawlers and drone speed from
-- WaveCurve.waveSpec. Use it before and after a change to enemies.json,
-- upgrades.json or WaveCurve.
--
-- Usage (from the repo root): lune run scripts/lune/balance-report

local DataModel = require("./lib/datamodel")

DataModel.mount(".", {})
local WaveCurve = DataModel.shared("WaveCurve")
local Config = DataModel.shared("Config")
local Content = DataModel.shared("Content")

-- CombatService's minimum gap between two swings.
local SWING_GAP = 0.4
-- How many waves the table lists.
local WAVES = 12

local wrench = Content.upgrade("Wrench")
print("Time to kill (hits, seconds) by wrench tier")
local header = { "enemy     " }
for tier = 0, wrench.maxTier do
	table.insert(header, string.format("tier %d     ", tier))
end
print(table.concat(header))
for _, enemy in Content.files().enemies do
	local cells = { string.format("%-10s", enemy.id) }
	for tier = 0, wrench.maxTier do
		local damage = Config.WRENCH_DAMAGE + tier * wrench.effectPerTier
		local hits = WaveCurve.hitsToKill(enemy.maxHealth, damage)
		local seconds = WaveCurve.minTtkSeconds(enemy.maxHealth, damage, SWING_GAP)
		table.insert(cells, string.format("%d / %.1fs   ", hits, seconds))
	end
	print(table.concat(cells))
end
print("")
print("Waves (WaveCurve.waveSpec; every two more players add a crawler)")
for _, players in { 1, 3 } do
	print(string.format("%d player(s)", players))
	for index = 1, WAVES do
		local wave = WaveCurve.waveSpec(index, players)
		print(
			string.format(
				"  wave %-3d drones %d  crawlers %d  drone speed %.1f%s",
				index,
				wave.drones,
				wave.crawlers,
				wave.droneSpeed,
				if wave.isBreather then "  breather" else ""
			)
		)
	end
end
