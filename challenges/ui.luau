--!strict

-- Client-only Level 3 check for the UI fundamentals lesson.
-- Run on the client during Play:
--   require(game.ReplicatedStorage.GameTests.challenges.ui).run(nil)
-- Not part of the default suite. No DataService or DataStore calls:
-- Module 6 adds server-side saving for player settings later.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

type Ctx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
	player: Player?,
}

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

	if not RunService:IsClient() then
		expect("ui_settings_gui", false, "run this challenge on the client during Play")
		print("TEST CLIENT DONE")
		return
	end

	local player = if ctx and ctx.player then ctx.player else Players.LocalPlayer
	if player == nil then
		expect("ui_settings_gui", false, "LocalPlayer is missing")
		print("TEST CLIENT DONE")
		return
	end

	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local gui = if playerGui then playerGui:FindFirstChild("BeaconSettings") else nil
	local guiOk = gui ~= nil and gui:IsA("ScreenGui") and gui.ResetOnSpawn == false and gui.DisplayOrder > 20
	expect(
		"ui_settings_gui",
		guiOk,
		if gui == nil
			then "PlayerGui.BeaconSettings is missing"
			elseif not gui:IsA("ScreenGui") then "BeaconSettings is not a ScreenGui"
			else string.format(
				"ResetOnSpawn=%s DisplayOrder=%d (need > 20)",
				tostring(gui.ResetOnSpawn),
				gui.DisplayOrder
			)
	)
	if not guiOk or gui == nil then
		expect("ui_settings_button", false, "BeaconSettings ScreenGui check failed")
		expect("ui_settings_toggle", false, "BeaconSettings ScreenGui check failed")
		print("TEST CLIENT DONE")
		return
	end

	local button = gui:FindFirstChild("MuteButton", true)
	local hasLayout = gui:FindFirstChildWhichIsA("UIListLayout", true) ~= nil
		or gui:FindFirstChildWhichIsA("UIGridLayout", true) ~= nil
	local buttonOk = button ~= nil and button:IsA("TextButton") and hasLayout and button.Text ~= ""
	expect(
		"ui_settings_button",
		buttonOk,
		if button == nil
			then "MuteButton is missing under BeaconSettings"
			elseif not button:IsA("TextButton") then "MuteButton is not a TextButton"
			elseif not hasLayout then "BeaconSettings needs a UIListLayout or UIGridLayout"
			else "MuteButton.Text is empty"
	)
	if not buttonOk or button == nil or not button:IsA("TextButton") then
		expect("ui_settings_toggle", false, "MuteButton check failed")
		print("TEST CLIENT DONE")
		return
	end

	local previous = player:GetAttribute("MusicMuted")
	player:SetAttribute("MusicMuted", false)
	task.wait(0.05)
	local offText = button.Text

	player:SetAttribute("MusicMuted", true)
	task.wait(0.05)
	local onText = button.Text

	player:SetAttribute("MusicMuted", previous)

	expect(
		"ui_settings_toggle",
		offText ~= "" and onText ~= "" and offText ~= onText,
		string.format("off=%q on=%q (MuteButton.Text must update when MusicMuted changes)", offText, onText)
	)

	print("TEST CLIENT DONE")
end

return {
	name = "ui",
	milestone = "m06-drone-wrench",
	run = run,
}
