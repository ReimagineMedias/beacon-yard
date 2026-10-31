--!strict

-- This LocalScript is the whole client. Rojo puts it in
-- StarterPlayerScripts, so it runs once for each player who joins. It
-- prints so you can see the client side of a Play session start in the
-- Output window next to the server line.

local Players = game:GetService("Players")

print("[Beacon Yard] client started for " .. Players.LocalPlayer.Name)
