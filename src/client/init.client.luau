--!strict

-- This LocalScript is the whole client. It draws the HUD and turns input
-- into requests. Coins, hits, and the round live on the server. Rojo
-- parents the sibling modules under this script, so they are required
-- as children. Nothing started here grants coins or applies damage.

type ClientModule = {
	start: () -> (),
}

local Accessibility = require(script.Accessibility) :: ClientModule
local Hud = require(script.Hud) :: ClientModule
local ShopGui = require(script.ShopGui) :: ClientModule
local CombatClient = require(script.CombatClient) :: ClientModule
local SoundClient = require(script.SoundClient) :: ClientModule
local CameraClient = require(script.CameraClient) :: ClientModule
local VfxClient = require(script.VfxClient) :: ClientModule
local SettingsGui = require(script.SettingsGui) :: ClientModule
local RotorClient = require(script.RotorClient) :: ClientModule

-- Accessibility first, so every other module reads the right options.
Accessibility.start()
Hud.start()
ShopGui.start()
CombatClient.start()
SoundClient.start()
CameraClient.start()
VfxClient.start()
SettingsGui.start()
RotorClient.start()
