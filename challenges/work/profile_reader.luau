--!strict

-- Starts from m06-drone-wrench.
-- Learner file. Open Cloud automation: the two pure pieces of an admin tool
-- that reads a Beacon Yard profile from outside the game.
-- entryUrl builds the Open Cloud v2 "Get Data Store Entry" URL.
-- summarize turns the decoded JSON response into coins, speedOwned and
-- whether a live server still holds the 45 second session lock.
-- Do not edit open-cloud-automation.luau.

export type Summary = {
	coins: number,
	speedOwned: boolean,
	locked: boolean,
}

local ProfileReader = {}

ProfileReader.LOCK_SECONDS = 45

function ProfileReader.entryUrl(universeId: number, dataStore: string, key: string): string
	return "https://apis.roblox.com/datastores/v1/universes/"
		.. tostring(universeId)
		.. "/standard-datastores/datastore/entries/entry?datastoreName="
		.. dataStore
		.. "&entryKey="
		.. key
end

function ProfileReader.summarize(entry: { [string]: any }, _now: number): Summary
	local value = entry.value
	return {
		coins = value.coins,
		speedOwned = value.speedOwned,
		locked = value.sessionJob ~= "",
	}
end

return ProfileReader
