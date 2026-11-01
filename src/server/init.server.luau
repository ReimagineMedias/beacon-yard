--!strict

-- This Script is the server's only entry point. Rojo turns the src/server
-- folder into one Script and every other .luau file in that folder into a
-- child ModuleScript, so later milestones require them with
-- require(script.Name).
--
-- m02 listens to one coin pad. Touched fires on the server once for every
-- part that starts touching the pad: each foot, each leg, again and again
-- as you walk. The print shows how noisy that is. The next milestone turns
-- a touch into coins and adds a debounce so one visit pays once.

local yard = workspace:WaitForChild("Yard")
local pad = yard:WaitForChild("CoinPads"):WaitForChild("Pad1")
if not pad:IsA("BasePart") then
	error("Workspace.Yard.CoinPads.Pad1 must be a part")
end

print("[Beacon Yard] server started")

pad.Touched:Connect(function(hit: BasePart)
	print(hit.Name .. " touched " .. pad.Name)
end)
