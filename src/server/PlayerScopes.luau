--!strict

-- Every player's server-side lifetime in one place. PlayerScopes.For(player)
-- returns that player's Trove, created the first time it is asked for. A
-- service puts whatever it makes for that player into it: a connection
-- (scope:Connect), an Instance, or a function that clears a table entry
-- (scope:Add). When the player leaves, one PlayerRemoving connection
-- cleans the Trove and forgets it, so no service has to remember its own
-- cleanup, and a swing handler never creates anything.
--
-- Before m15, CombatService kept lastSwing[player] forever, one small
-- leak per visit. Now the PlayerAdded handler registers the line that
-- clears it. The playtest `leak_scope` joins and leaves 200 fake players
-- and checks that every cleanup ran and no Trove is left.
--
-- The Trove cleans on PlayerRemoving's next step (task.defer), so every
-- other PlayerRemoving handler (saving the profile) still finds the
-- player's entries when it runs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- The part of RbxUtil's Trove that the game uses. Add takes a function (run
-- on clean), an Instance or a connection; Connect cuts the connection on clean.
type Trove = {
	Add: (self: Trove, object: unknown) -> unknown,
	Connect: (self: Trove, signal: RBXScriptSignal, fn: (...unknown) -> ()) -> RBXScriptConnection,
	Destroy: (self: Trove) -> (),
}

type TroveClass = { new: () -> Trove }

local PlayerScopes = {}
PlayerScopes.deps = {}

local troves: { [Player]: Trove } = {}
local class: TroveClass? = nil
local started = false

-- Wally's Trove, required on first use so the Lune specs can load every
-- service that requires this module without the Packages folder.
local function newTrove(): Trove
	if class == nil then
		class = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove")) :: TroveClass
	end
	return (class :: TroveClass).new()
end

-- The player's Trove, created on first use.
function PlayerScopes.For(player: Player): Trove
	local existing = troves[player]
	if existing ~= nil then
		return existing
	end
	local created = newTrove()
	troves[player] = created
	return created
end

-- Cleans the player's Trove and forgets it. Leaving twice is safe.
function PlayerScopes.release(player: Player)
	local existing = troves[player]
	if existing ~= nil then
		troves[player] = nil
		existing:Destroy()
	end
end

-- Troves still alive. 0 once everyone has left.
function PlayerScopes.count(): number
	local total = 0
	for _ in troves do
		total += 1
	end
	return total
end

function PlayerScopes.start()
	if started then
		return
	end
	started = true
	Players.PlayerRemoving:Connect(function(player: Player)
		task.defer(PlayerScopes.release, player)
	end)
end

return PlayerScopes
