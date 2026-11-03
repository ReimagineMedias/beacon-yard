--!strict

-- This LocalScript is the whole client. It draws the HUD and, in later
-- milestones, turns input into requests. Coins live on the server. Rojo
-- parents the sibling modules under this script, so they are required
-- as children. Nothing started here grants coins.

type ClientModule = {
	start: () -> (),
}

local Hud = require(script.Hud) :: ClientModule

Hud.start()
