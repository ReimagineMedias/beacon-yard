--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for the pure half of an Open Cloud admin tool: the v2 entry
-- URL and a summary of a decoded DataStoreEntry. The record shape is the one
-- DataService writes to BeaconYard_v1: coins, speedOwned, sessionJob, sessionAt.
-- Not part of the default suite. It reads only work/profile_reader.luau.
-- The universe id below is a made-up small number, not a real experience.

type Summary = {
	coins: number,
	speedOwned: boolean,
	locked: boolean,
}

local ProfileReader = require(script.Parent:WaitForChild("work"):WaitForChild("profile_reader")) :: {
	entryUrl: (universeId: number, dataStore: string, key: string) -> string,
	summarize: (entry: { [string]: any }, now: number) -> Summary,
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

local function summarize(entry: { [string]: any }, now: number): Summary?
	local ok, result = pcall(ProfileReader.summarize, entry, now)
	if ok then
		return result
	end
	return nil
end

local function run(ctx: ChallengeCtx?)
	local url = ProfileReader.entryUrl(1234, "BeaconYard_v1", "42")
	local wanted = "https://apis.roblox.com/cloud/v2/universes/1234/data-stores/BeaconYard_v1/entries/42"
	expect(ctx, "cloud_url", url == wanted, "got " .. url)

	local now = 1000
	local live = summarize({
		path = "universes/1234/data-stores/BeaconYard_v1/entries/42",
		id = "42",
		value = { coins = 85, speedOwned = true, sessionJob = "job-a", sessionAt = now - 10 },
	}, now)
	expect(
		ctx,
		"cloud_live_lock",
		live ~= nil and live.coins == 85 and live.speedOwned == true and live.locked == true,
		"a record claimed 10 seconds ago should read 85 coins, speed owned, locked"
	)

	local stale = summarize({
		id = "42",
		value = { coins = 85, speedOwned = false, sessionJob = "job-a", sessionAt = now - 300 },
	}, now)
	expect(
		ctx,
		"cloud_stale_lock",
		stale ~= nil and stale.locked == false,
		"a lock last touched 300 seconds ago is older than 45 seconds and no longer held"
	)

	local released = summarize({
		id = "42",
		value = { coins = 10, speedOwned = false, sessionJob = "", sessionAt = 0 },
	}, now)
	expect(
		ctx,
		"cloud_released",
		released ~= nil and released.locked == false and released.coins == 10,
		"a released record (empty sessionJob) is not locked"
	)

	local junk = summarize({ id = "42", value = { coins = "lots" } }, now)
	expect(
		ctx,
		"cloud_bad_value",
		junk ~= nil and junk.coins == 0 and junk.speedOwned == false and junk.locked == false,
		"a value with the wrong types should read as 0 coins, no speed, not locked"
	)

	local missing = summarize({ id = "42" }, now)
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
	milestone = "m06-drone-wrench",
	run = run,
}
