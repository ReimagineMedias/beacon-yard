--!strict

-- This Script is the server's only entry point. Rojo turns the src/server
-- folder into one Script and every other .luau file in that folder into a
-- child ModuleScript, so later milestones require them with
-- require(script.Name). For now it only prints, which is enough to prove
-- that Rojo synced and that Play started a server.

print("[Beacon Yard] server started")
