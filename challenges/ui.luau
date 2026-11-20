--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for the settings menu. Not part of the default suite.
-- Require this module from the server script's require cache (see the
-- solution notes). A command-bar require sees an empty profile.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: {
	DATASTORE_NAME: string,
}

type Profile = {
	coins: number,
	speedOwned: boolean,
	musicMuted: boolean?,
}

type DataApi = {
	save: (player: Player) -> boolean,
	claimUser: (userId: number) -> (Profile, boolean),
	setMusicMuted: ((player: Player, muted: boolean) -> ())?,
}

type Ctx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
	player: Player?,
}

local function serverModule(name: string): ModuleScript
	local server = ServerScriptService:WaitForChild("Server")
	local child = server:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error(name .. " is not a ModuleScript")
	end
	return child
end

local DataService = require(serverModule("DataService")) :: DataApi

local function run(ctx: Ctx?)
	local function expect(name: string, ok: boolean, reason: string)
		if type(ctx) == "table" and ctx.expect then
			ctx.expect(name, ok, reason)
		elseif ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end

	local player = if ctx and ctx.player then ctx.player else Players:GetPlayers()[1]
	if player == nil then
		expect("ui_settings", false, "no player in the server")
		print("TEST SUITE DONE")
		return
	end

	local setMusicMuted = DataService.setMusicMuted
	if setMusicMuted == nil then
		expect("ui_settings_api", false, "DataService.setMusicMuted is missing")
		print("TEST SUITE DONE")
		return
	end

	local storeOk, storeOrErr = pcall(function()
		return DataStoreService:GetDataStore(Config.DATASTORE_NAME)
	end)
	if not storeOk or storeOrErr == nil then
		expect("ui_settings", false, "store unavailable: " .. tostring(storeOrErr))
		print("TEST SUITE DONE")
		return
	end
	local dataStore = storeOrErr :: DataStore

	setMusicMuted(player, false)
	local savedOff = DataService.save(player)
	local offOk, offRaw = pcall(function()
		return dataStore:GetAsync(tostring(player.UserId))
	end)
	local offRecord = if offOk and typeof(offRaw) == "table" then offRaw :: { [string]: unknown } else nil
	expect(
		"ui_settings_off",
		savedOff and player:GetAttribute("MusicMuted") == false and offRecord ~= nil and offRecord.musicMuted == false,
		string.format(
			"saved=%s attribute=%s musicMuted=%s",
			tostring(savedOff),
			tostring(player:GetAttribute("MusicMuted")),
			tostring(if offRecord then offRecord.musicMuted else offRaw)
		)
	)

	setMusicMuted(player, true)
	local savedOn = DataService.save(player)
	local onOk, onRaw = pcall(function()
		return dataStore:GetAsync(tostring(player.UserId))
	end)
	local onRecord = if onOk and typeof(onRaw) == "table" then onRaw :: { [string]: unknown } else nil
	expect(
		"ui_settings_on",
		savedOn and player:GetAttribute("MusicMuted") == true and onRecord ~= nil and onRecord.musicMuted == true,
		string.format(
			"saved=%s attribute=%s musicMuted=%s",
			tostring(savedOn),
			tostring(player:GetAttribute("MusicMuted")),
			tostring(if onRecord then onRecord.musicMuted else onRaw)
		)
	)

	local loaded = DataService.claimUser(player.UserId)
	local afterOk, afterRaw = pcall(function()
		return dataStore:GetAsync(tostring(player.UserId))
	end)
	local afterRecord = if afterOk and typeof(afterRaw) == "table" then afterRaw :: { [string]: unknown } else nil
	expect(
		"ui_settings_reload",
		loaded.musicMuted == true and afterRecord ~= nil and afterRecord.musicMuted == true,
		string.format(
			"loaded=%s stored=%s",
			tostring(loaded.musicMuted),
			tostring(if afterRecord then afterRecord.musicMuted else afterRaw)
		)
	)

	print("TEST SUITE DONE")
end

return {
	name = "ui",
	milestone = "m06-drone-wrench",
	run = run,
}
