--!strict

-- Starts from m14-ship.
-- Learner file. Open Cloud automation: the two pure pieces of an admin tool
-- that reads a Beacon Yard profile from outside the game.
-- At m14-ship the profile is in the DataStore BeaconYard_v2 under the key
-- Player_<UserId>. ProfileStore keeps the game's fields in an envelope:
-- value.Data has coins and speedOwned, and value.MetaData.ActiveSession is a
-- table while a server holds the profile and missing once it is released.
-- entryUrl builds the Open Cloud v2 "Get Data Store Entry" URL.
-- summarize turns the decoded JSON response into coins, speedOwned and
-- whether a server holds the profile.
-- Do not edit open-cloud-automation.luau.

export type Summary = {
	coins: number,
	speedOwned: boolean,
	locked: boolean,
}

local ProfileReader = {}

function ProfileReader.entryUrl(universeId: number, dataStore: string, key: string): string
	return "https://apis.roblox.com/datastores/v1/universes/"
		.. tostring(universeId)
		.. "/standard-datastores/datastore/entries/entry?datastoreName="
		.. dataStore
		.. "&entryKey="
		.. key
end

function ProfileReader.summarize(entry: { [string]: any }): Summary
	local value = entry.value
	return {
		coins = value.coins,
		speedOwned = value.speedOwned,
		locked = value.sessionJob ~= "",
	}
end

return ProfileReader
