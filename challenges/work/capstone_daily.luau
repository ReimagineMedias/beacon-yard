--!strict

-- Starts from m06-drone-wrench.
-- Learner file. Capstone project: a daily grant stored with the profile.
-- Grant the amount once per interval. A second call inside the interval pays 0.
-- The write is UpdateAsync. Do not edit capstone_daily.luau.

export type DailyProfile = {
	coins: number,
	lastDaily: number,
}

local Daily = {}

function Daily.grant(profile: DailyProfile, now: number, interval: number, amount: number): number
	profile.coins = profile.coins + amount
	profile.lastDaily = now
	return amount
end

function Daily.writeName(): string
	return "SetAsync"
end

return Daily
