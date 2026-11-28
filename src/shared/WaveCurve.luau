--!strict

-- Pure difficulty and balance rules for Beacon Yard.
-- It counts hits to kill and the fastest kill time for a weapon.
-- It builds each wave: a sawtooth where every third wave is a breather.
-- Drone and crawler counts grow with the wave and the player count, with caps.
-- Drone speed stays below the walk speed so new players can still kite.
-- It also labels telemetry as too hard, too easy or in band.
-- This is the finished version of the difficulty-and-balance challenge, now
-- used by RoundService, DroneService and CrawlerService (m16).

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

function Balance.hitsToKill(maxHealth: number, damage: number): number
	if maxHealth <= 0 then
		return 0
	end
	if damage <= 0 then
		return math.huge
	end
	return math.ceil(maxHealth / damage)
end

function Balance.minTtkSeconds(maxHealth: number, damage: number, cooldownSeconds: number): number
	local hits = Balance.hitsToKill(maxHealth, damage)
	if hits == math.huge then
		return math.huge
	end
	if hits <= 1 then
		return 0
	end
	return (hits - 1) * cooldownSeconds
end

function Balance.waveSpec(waveIndex: number, playerCount: number): WaveSpec
	local wave = math.max(1, math.floor(waveIndex))
	local players = math.max(1, math.floor(playerCount))
	local playerBonus = math.floor((players - 1) / 2)

	if wave % 3 == 0 then
		return {
			wave = wave,
			drones = 1,
			crawlers = math.clamp(1 + playerBonus, 1, Balance.MAX_CRAWLERS),
			droneSpeed = Balance.BASE_DRONE_SPEED,
			isBreather = true,
		}
	end

	return {
		wave = wave,
		drones = math.clamp(1 + math.floor((wave - 1) / 2), 1, Balance.MAX_DRONES),
		crawlers = math.clamp(1 + (wave - 1) + playerBonus, 1, Balance.MAX_CRAWLERS),
		droneSpeed = math.min(Balance.BASE_DRONE_SPEED + (wave - 1) * 0.5, Balance.MAX_DRONE_SPEED),
		isBreather = false,
	}
end

function Balance.classifyTelemetry(summary: TelemetrySummary, targetMin: number, targetMax: number): string
	if summary.survivalRate < targetMin then
		return "too_hard"
	end
	if summary.medianDeathSeconds ~= nil and summary.medianDeathSeconds < 10 then
		return "too_hard"
	end
	if summary.survivalRate > targetMax then
		return "too_easy"
	end
	return "in_band"
end

return Balance
