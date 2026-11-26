--!strict
--# selene: allow(unused_variable)

-- Starts from m14-ship.
-- Learner file. Pure difficulty-curve, TTK and telemetry balance rules for
-- Beacon Yard. Do not edit difficulty-and-balance.luau.

local Balance = {}

Balance.BASE_WALK_SPEED = 16
Balance.BASE_DRONE_SPEED = 12
Balance.MAX_DRONE_SPEED = 15.5
Balance.MAX_DRONES = 3
Balance.MAX_CRAWLERS = 6

export type WaveSpec = {
	wave: number,
	drones: number,
	crawlers: number,
	droneSpeed: number,
	isBreather: boolean,
}

export type TelemetrySummary = {
	survivalRate: number,
	medianDeathSeconds: number?,
}

-- Whole hits required to drop `maxHealth` to 0 or below at `damage` per hit.
-- Returns math.huge when damage <= 0, and 0 when maxHealth <= 0.
function Balance.hitsToKill(maxHealth: number, damage: number): number
	return 0
end

-- Minimum time in seconds to deal `hitsToKill` hits separated by `cooldownSeconds`.
-- The first hit lands at t = 0, so 1 hit takes 0 s and 3 hits take 2 * cooldown.
function Balance.minTtkSeconds(maxHealth: number, damage: number, cooldownSeconds: number): number
	return 0
end

-- Generates a sawtooth wave spec for `waveIndex` (>= 1) and `playerCount` (>= 1):
--   - Every 3rd wave (waveIndex % 3 == 0) is a breather: isBreather = true,
--     drones = 1, crawlers = math.clamp(1 + math.floor((playerCount - 1) / 2), 1, MAX_CRAWLERS),
--     droneSpeed = BASE_DRONE_SPEED.
--   - Non-breather waves escalate with waveIndex and playerCount:
--       drones = math.clamp(1 + math.floor((waveIndex - 1) / 2), 1, MAX_DRONES)
--       crawlers = math.clamp(1 + (waveIndex - 1) + math.floor((playerCount - 1) / 2), 1, MAX_CRAWLERS)
--       droneSpeed = math.min(BASE_DRONE_SPEED + (waveIndex - 1) * 0.5, MAX_DRONE_SPEED)
--   - Never exceeds MAX_DRONES, MAX_CRAWLERS, or MAX_DRONE_SPEED (strictly below BASE_WALK_SPEED).
function Balance.waveSpec(waveIndex: number, playerCount: number): WaveSpec
	return {
		wave = waveIndex,
		drones = 1,
		crawlers = 1,
		droneSpeed = Balance.BASE_DRONE_SPEED,
		isBreather = false,
	}
end

-- Classifies a wave's telemetry against target survival band [targetMin, targetMax]:
--   - "too_hard" when survivalRate < targetMin (or medianDeathSeconds ~= nil and medianDeathSeconds < 10)
--   - "too_easy" when survivalRate > targetMax
--   - "in_band" otherwise
function Balance.classifyTelemetry(summary: TelemetrySummary, targetMin: number, targetMax: number): string
	return "in_band"
end

return Balance
