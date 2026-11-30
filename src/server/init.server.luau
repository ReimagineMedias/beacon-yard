--!strict

-- Rojo turns this folder into one Script, and each sibling file into a
-- child ModuleScript. Require those children with require(script.X); a
-- path like script.Parent would point at ServerScriptService instead.
-- This script is the only boot path, and it does not do gameplay itself.
-- From m11 the same script boots either place of the experience: PlaceRole
-- says whether this server is the Lobby, a Match, or Solo (one place, the
-- way the game ran before). From m15 every service module lists what it
-- needs in `deps`, a role is a short list of root services, and Loader
-- works out the order, runs every init and then every start, and refuses
-- an unknown dependency or a cycle before it calls anything.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlaceRole = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PlaceRole")) :: {
	current: () -> string,
	configured: () -> boolean,
}
local Loader = require(script.Loader)
local TestHooks = require(script.TestHooks)

-- The services each place is for. The loader adds what they need.
local ROLES: { [string]: { string } } = {
	Lobby = {
		"SettingsService",
		"WorldLook",
		"PassService",
		"Analytics",
		"StrikeService",
		"QueueService",
		"LeaderboardService",
		"RestartNotice",
	},
	Solo = {
		"SettingsService",
		"WorldLook",
		"CombatService",
		"CoinService",
		"ShopService",
		"RoundService",
		"ExhibitService",
		"QuestService",
		"TeamService",
		"AnnounceService",
		"PolicyProbe",
		"CoopService",
		"OfferService",
		"FtueService",
		"RestartNotice",
		"ExchangeService",
	},
}
ROLES.Match = table.clone(ROLES.Solo)
table.insert(ROLES.Match, "MatchService")

local role = PlaceRole.current()
local roots = ROLES[role] or error("Boot: no service list for the role " .. role, 0)
if role == "Solo" and not PlaceRole.configured() then
	warn("[Ids] PLACE_ID or YARD_PLACE_ID is 0, so this runs as one place: the yard, with no lobby or queue.")
end

-- Every sibling module with a `deps` list is a service. Each phase runs
-- under the service's own name in the Memory Categories view, and is timed.
local specs: { Loader.ServiceSpec } = {}
local modules: { [string]: Loader.Module } = {}
local times: { [string]: { init: number, start: number } } = {}
local function timed(name: string, phase: "init" | "start", fn: unknown): (...unknown) -> ()
	local run = fn :: (...unknown) -> ()
	return function(...: unknown)
		debug.setmemorycategory(name)
		local began = os.clock()
		run(...)
		times[name][phase] = (os.clock() - began) * 1000
		debug.resetmemorycategory()
	end
end
-- require through a variable: the type checker only follows literal paths.
local requireModule = require :: (ModuleScript) -> unknown
for _, child in script:GetChildren() do
	if not child:IsA("ModuleScript") then
		continue
	end
	local service: unknown = requireModule(child)
	local deps = if typeof(service) == "table" then (service :: { deps: { string }? }).deps else nil
	if deps ~= nil then
		local real = service :: Loader.Module
		table.insert(specs, { name = child.Name, deps = deps })
		times[child.Name] = { init = 0, start = 0 }
		-- Wrapped, but still reaching the real module's functions (handles, setActive).
		local wrapped = setmetatable({
			init = if real.init then timed(child.Name, "init", real.init) else nil,
			start = if real.start then timed(child.Name, "start", real.start) else nil,
		}, { __index = real })
		modules[child.Name] = (wrapped :: unknown) :: Loader.Module
	end
end

local ok, err = Loader.boot(specs, modules, roots)
if not ok then
	error("Boot: " .. tostring(err), 0)
end
local order = Loader.order(specs, roots) :: { string }
for _, name in order do
	print(string.format("Loader: %s init %.1f ms, start %.1f ms", name, times[name].init, times[name].start))
end
print(string.format("Loader: %s role booted %d services", role, #order))
-- The playtest reads the order back to check the graph.
script:SetAttribute("BootOrder", table.concat(order, ","))

TestHooks.install(script)
