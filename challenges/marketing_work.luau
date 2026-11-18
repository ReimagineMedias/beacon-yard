--!strict

-- Starts from m06-drone-wrench.
-- Learner file. Four small rules from the marketing lesson. Do not edit
-- marketing.luau.
--
-- Thumbnail personalization shows each thumbnail to some players and counts
-- the qualified plays it earns. Read the numbers before you pick a winner.

local Work = {}

export type ThumbStats = {
	impressions: number,
	qualifiedPlays: number,
}

export type JoinData = {
	LaunchData: string?,
}

-- Qualified play through rate: qualified plays divided by impressions, a
-- fraction between 0 and 1. A thumbnail nobody has seen has a rate of 0.
function Work.playThroughRate(stats: ThumbStats): number
	return stats.qualifiedPlays
end

-- Which thumbnail leads? Returns "a", "b" or "keep testing". Both
-- thumbnails need at least minImpressions before anyone leads, the higher
-- rate leads, and an exact tie keeps testing.
function Work.leader(a: ThumbStats, b: ThumbStats, minImpressions: number): string
	return "a"
end

-- Thumbnail personalization only starts when 2 to 5 thumbnails are active.
function Work.personalizationReady(activeCount: number): boolean
	return activeCount >= 1
end

-- A campaign or share link can carry LaunchData. True only when the join
-- data exists and its LaunchData is exactly the expected text.
function Work.joinedFromCampaign(joinData: JoinData?, expected: string): boolean
	return true
end

return Work
