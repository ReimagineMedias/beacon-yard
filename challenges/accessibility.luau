--!strict

-- Starts from m07-feel.
-- Level 3 for the accessibility section: a third option, HighContrast.
-- Run it with RunGameTests:Invoke("accessibility") (see the challenges README),
-- because it calls the live SettingsService and the runner requires it in the
-- server script's require cache.
-- HighContrast starts false on every player, SetSetting accepts a
-- boolean for it, and anything else is still refused. Not part of the
-- default suite.

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local NAME = "accessibility_high_contrast"

type SettingsApi = {
	set: (player: Player, name: unknown, value: unknown) -> boolean,
}

local function run(ctx: { expect: ((name: string, ok: boolean, reason: string) -> ())? }?)
	local function expect(name: string, ok: boolean, reason: string)
		if type(ctx) == "table" and ctx.expect then
			ctx.expect(name, ok, reason)
		elseif ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end

	local server = ServerScriptService:FindFirstChild("Server")
	local moduleScript = server and server:FindFirstChild("SettingsService")
	if moduleScript == nil or not moduleScript:IsA("ModuleScript") then
		expect(NAME, false, "ServerScriptService.Server.SettingsService is missing")
		return
	end
	local SettingsService = require(moduleScript) :: SettingsApi
	local player = Players:GetPlayers()[1]
	if player == nil then
		expect(NAME, false, "no player in the server")
		return
	end

	local startedFalse = player:GetAttribute("HighContrast") == false
	local on = SettingsService.set(player, "HighContrast", true)
	local readOn = player:GetAttribute("HighContrast") == true
	local refused = SettingsService.set(player, "HighContrast", 1) == false
	local off = SettingsService.set(player, "HighContrast", false)
	local readOff = player:GetAttribute("HighContrast") == false
	if startedFalse and on and readOn and refused and off and readOff then
		expect(NAME, true, "")
	else
		expect(
			NAME,
			false,
			string.format(
				"startedFalse=%s on=%s readOn=%s refused=%s off=%s readOff=%s",
				tostring(startedFalse),
				tostring(on),
				tostring(readOn),
				tostring(refused),
				tostring(off),
				tostring(readOff)
			)
		)
	end
end

return {
	name = "accessibility",
	milestone = "m07-feel",
	run = run,
}
