--!strict

-- Starts from m14-ship.
-- Level 3 check for the pure half of an Open Cloud admin tool: the v2 entry
-- URL and a summary of a decoded DataStoreEntry. At m14-ship the profile is
-- in the DataStore BeaconYard_v2 (Config.PROFILE_STORE_NAME) under the key
-- Player_<UserId>. ProfileStore wraps the game's fields in an envelope:
-- value.Data holds coins and speedOwned, and value.MetaData.ActiveSession is
-- a table {PlaceId, JobId, SessionId} while a server holds the profile and
-- is missing once the profile is released.
-- Not part of the default suite. Run it with
-- RunGameTests:Invoke("open-cloud-automation") (see challenges/README.md).
-- It reads only work/profile_reader.luau.
-- The universe id below is a made-up small number, not a real experience.

type Summary = {
	coins: number,
	speedOwned: boolean,
	locked: boolean,
}

local ProfileReader = require(script.Parent:WaitForChild("work"):WaitForChild("profile_reader")) :: {
	entryUrl: (universeId: number, dataStore: string, key: string) -> string,
	summarize: (entry: { [string]: any }) -> Summary,
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local function expect(ctx: ChallengeCtx?, name: string, ok: boolean, reason: string)
	if ctx ~= nil and ctx.expect ~= nil then
		ctx.expect(name, ok, reason)
		return
	end
	if ok then
		print("TEST PASS " .. name)
	else
		print("TEST FAIL " .. name .. ": " .. reason)
	end
end

local function summarize(entry: { [string]: any }): Summary?
	local ok, result = pcall(ProfileReader.summarize, entry)
	if ok then
		return result
	end
	return nil
end

local function run(ctx: ChallengeCtx?)
	local url = ProfileReader.entryUrl(1234, "BeaconYard_v2", "Player_42")
	local wanted = "https://apis.roblox.com/cloud/v2/universes/1234/data-stores/BeaconYard_v2/entries/Player_42"
	expect(ctx, "cloud_url", url == wanted, "got " .. url)

	local live = summarize({
		path = "universes/1234/data-stores/BeaconYard_v2/entries/Player_42",
		id = "Player_42",
		value = {
			Data = { coins = 85, speedOwned = true },
			MetaData = { ActiveSession = { 1, "job-a", "session-a" } },
		},
	})
	expect(
		ctx,
		"cloud_live_lock",
		live ~= nil and live.coins == 85 and live.speedOwned == true and live.locked == true,
		"a profile with MetaData.ActiveSession should read 85 coins, speed owned, locked"
	)

	local released = summarize({
		id = "Player_42",
		value = {
			Data = { coins = 10, speedOwned = false },
			MetaData = {},
		},
	})
	expect(
		ctx,
		"cloud_released",
		released ~= nil and released.locked == false and released.coins == 10,
		"a released profile (no MetaData.ActiveSession) is not locked and still reads its coins"
	)

	local flat = summarize({
		id = "42",
		value = { coins = 85, speedOwned = true, sessionJob = "job-a", sessionAt = 990 },
	})
	expect(
		ctx,
		"cloud_envelope_only",
		flat ~= nil and flat.coins == 0 and flat.speedOwned == false and flat.locked == false,
		"the fields sit under value.Data; a flat BeaconYard_v1 record is not a profile and reads as blank"
	)

	local junk = summarize({
		id = "Player_42",
		value = { Data = { coins = "lots", speedOwned = "yes" }, MetaData = { ActiveSession = "job-a" } },
	})
	expect(
		ctx,
		"cloud_bad_value",
		junk ~= nil and junk.coins == 0 and junk.speedOwned == false and junk.locked == false,
		"wrong types should read as 0 coins, no speed, not locked (ActiveSession must be a table)"
	)

	local missing = summarize({ id = "Player_42" })
	expect(
		ctx,
		"cloud_no_value",
		missing ~= nil and missing.coins == 0 and missing.locked == false,
		"an entry with no value should read as a blank profile, not throw"
	)

	print("TEST SUITE DONE")
end

return {
	name = "open-cloud-automation",
	milestone = "m14-ship",
	run = run,
}
