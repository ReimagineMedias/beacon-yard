--!strict

-- This LocalScript is the whole client. It draws the HUD and turns input
-- into requests. Coins, hits, and the round live on the server. Rojo
-- parents the sibling modules under this script, so they are required
-- as children. Nothing started here grants coins or applies damage.

type ClientModule = {
	start: () -> (),
}

local Store = require(script.Store) :: ClientModule
local Accessibility = require(script.Accessibility) :: ClientModule
local Hud = require(script.Hud) :: ClientModule
local ShopGui = require(script.ShopGui) :: ClientModule
local CombatClient = require(script.CombatClient) :: ClientModule
local SoundClient = require(script.SoundClient) :: ClientModule
local CameraClient = require(script.CameraClient) :: ClientModule
local VfxClient = require(script.VfxClient) :: ClientModule
local SettingsGui = require(script.SettingsGui) :: ClientModule
local RotorClient = require(script.RotorClient) :: ClientModule
local DroneClient = require(script.DroneClient) :: ClientModule
local ProgressGui = require(script.ProgressGui) :: ClientModule
local FtueClient = require(script.FtueClient) :: ClientModule
local QuestGui = require(script.QuestGui) :: ClientModule
local OfferBanner = require(script.OfferBanner) :: ClientModule
local SeasonBanner = require(script.SeasonBanner) :: ClientModule

-- The store first: every screen reads the player's state from it.
-- Then Accessibility, so every other module reads the right options.
Store.start()
Accessibility.start()
Hud.start()
ShopGui.start()
CombatClient.start()
SoundClient.start()
CameraClient.start()
VfxClient.start()
SettingsGui.start()
RotorClient.start()
-- Draws the streamed drones (m15).
DroneClient.start()
-- The design pass (m16): progress panel, quest board, first-session cues, offers.
ProgressGui.start()
QuestGui.start()
FtueClient.start()
OfferBanner.start()
-- The live season (m17).
SeasonBanner.start()
