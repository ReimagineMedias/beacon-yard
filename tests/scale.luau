--!strict

-- Playtest checks for the engineering-at-scale systems (m15). The server
-- suite (init.luau) calls this after the round checks, in the same Play
-- session. Each check prints TEST PASS, TEST FAIL or TEST SKIP like the
-- rest of the suite. Pure logic has Jest specs (unit/specs); these checks
-- cover the wiring the specs cannot: boot, lifetimes, replicated state,
-- the network meter, the remote guard, shared strikes and streaming.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPack = game:GetService("StarterPack")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Content = require(Shared:WaitForChild("Content"))

type Helpers = {
	expect: (name: string, ok: boolean, reason: string) -> (),
	skip: (name: string, reason: string) -> (),
	waitFor: (seconds: number, predicate: () -> boolean) -> boolean,
	coinValue: (player: Player) -> number,
}

local function serverModule(name: string): ModuleScript
	local child = ServerScriptService:WaitForChild("Server"):WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error(name .. " is not a ModuleScript")
	end
	return child
end

type Scope = { Add: (self: Scope, item: () -> ()) -> () }
type Op = { path: string, value: unknown, remove: boolean? }

local PlayerScopes = require(serverModule("PlayerScopes")) :: {
	For: (player: Player) -> Scope,
	release: (player: Player) -> (),
	count: () -> number,
}
local PlayerState = require(serverModule("PlayerState")) :: {
	get: (player: Player) -> { coins: number, zone: string },
	pending: (player: Player) -> { Op },
}
local DataService = require(serverModule("DataService")) :: {
	addCoins: (player: Player, amount: number) -> number,
}
local NetMeter = require(serverModule("NetMeter")) :: {
	report: () -> { { system: string, bytesPerSecond: number } },
}
local RemoteGuard = require(serverModule("RemoteGuard")) :: {
	check: (name: string, player: Player, args: { unknown }, count: number) -> (boolean, string?),
}
local DroneService = require(serverModule("DroneService")) :: {
	sentTime: (seq: unknown, alpha: unknown) -> number?,
	histories: () -> { [number]: { samples: { unknown } } },
}
local CrawlerService = require(serverModule("CrawlerService")) :: {
	spawnForTest: (position: Vector3, target: Vector3) -> Model,
}
local StrikeService = require(serverModule("StrikeService")) :: {
	receive: (raw: unknown) -> boolean,
	record: (player: Player) -> { strikes: { { kind: string, server: string } } },
}

return function(player: Player, helpers: Helpers)
	local expect = helpers.expect

	-- The loader booted every service. Each init ran before any start, so
	-- the wrench was in StarterPack before the yard was built.
	local order = ServerScriptService:WaitForChild("Server"):GetAttribute("BootOrder")
	local names = if typeof(order) == "string" then string.split(order, ",") else {}
	local booted = table.find(names, "CombatService") ~= nil and table.find(names, "MapBuilder") ~= nil
	expect(
		"boot_order",
		#names > 10 and booted and StarterPack:FindFirstChild("Wrench") ~= nil,
		"BootOrder was " .. tostring(order)
	)

	-- 200 players join and leave: every cleanup in their scope runs once
	-- and no Trove is left behind.
	local before = PlayerScopes.count()
	local cleaned = 0
	for _ = 1, 200 do
		local fake = ({} :: unknown) :: Player
		PlayerScopes.For(fake):Add(function()
			cleaned += 1
		end)
		PlayerScopes.release(fake)
	end
	local after = PlayerScopes.count()
	expect(
		"leak_scope",
		cleaned == 200 and after == before,
		string.format("cleaned %d of 200; scopes %d -> %d", cleaned, before, after)
	)

	-- Content data feeds Config.
	expect(
		"content_config",
		Config.SPEED_PRICE == Content.price("Speed") and Config.DRONE_MAX_HEALTH == Content.enemy("Drone").maxHealth,
		"Config does not read the data files"
	)

	-- Coins reach PlayerState; a change becomes a "coins" op, and the next
	-- Heartbeat sends it as one numbered diff.
	local coinsMatch = PlayerState.get(player).coins == helpers.coinValue(player)
	DataService.addCoins(player, 1)
	local ops = PlayerState.pending(player)
	local hasCoins = false
	for _, op in ops do
		hasCoins = hasCoins or op.path == "coins"
	end
	local flushed = helpers.waitFor(1, function()
		return #PlayerState.pending(player) == 0
	end)
	DataService.addCoins(player, -1)
	expect(
		"state_sync",
		coinsMatch and hasCoins and flushed,
		string.format("match=%s op=%s flushed=%s", tostring(coinsMatch), tostring(hasCoins), tostring(flushed))
	)

	local zoned = helpers.waitFor(2, function()
		return PlayerState.get(player).zone ~= ""
	end)
	expect("state_zone", zoned, "zone stayed empty")

	-- The meter has seen the state stream (and the drone stream).
	local systems: { [string]: boolean } = {}
	local seen: { string } = {}
	for _, row in NetMeter.report() do
		systems[row.system] = true
		table.insert(seen, row.system)
	end
	expect(
		"net_meter",
		systems.PlayerState == true and systems.DroneStream == true,
		"systems seen: " .. table.concat(seen, ", ")
	)

	-- The guard stops a bad item, an extra argument and a burst.
	local badItem = RemoteGuard.check("ShopBuy", player, { "FreeCoins" }, 1)
	local extraArg = RemoteGuard.check("SetSetting", player, { "LargeText", true, 5 }, 3)
	local nanSwing = RemoteGuard.check("Swing", player, { Vector3.new(0 / 0, 0, 0), Vector3.one }, 2)
	local burstStopped = false
	for _ = 1, 10 do
		local ok, reason = RemoteGuard.check("StateSync", player, {}, 0)
		if not ok and reason == "rate" then
			burstStopped = true
		end
	end
	expect(
		"remote_guard",
		not badItem and not extraArg and not nanSwing and burstStopped,
		string.format(
			"badItem=%s extraArg=%s nanSwing=%s burstStopped=%s",
			tostring(badItem),
			tostring(extraArg),
			tostring(nanSwing),
			tostring(burstStopped)
		)
	)

	-- A strike another server published for this player is merged in.
	local merged = StrikeService.receive({ u = player.UserId, k = "speed", t = os.time(), s = "playtest-server" })
	local found = false
	for _, strike in StrikeService.record(player).strikes do
		found = found or strike.server == "playtest-server"
	end
	expect("strike_merge", merged and found, string.format("merged=%s found=%s", tostring(merged), tostring(found)))

	-- The beacon streams to every client from the start.
	local yard = workspace:FindFirstChild("Yard")
	local beacon = yard and yard:FindFirstChild("Beacon")
	expect(
		"streaming_modes",
		beacon ~= nil and beacon:IsA("Model") and beacon.ModelStreamingMode == Enum.ModelStreamingMode.Persistent,
		"Yard.Beacon is not Persistent"
	)

	-- The drone is a table on the server (m15): no Drone part to replicate,
	-- health on the DroneState folder, a bounded history per drone, and
	-- sentTime refuses claims that are not a send it remembers.
	local historyBounded = true
	for _, history in DroneService.histories() do
		historyBounded = historyBounded and #history.samples <= 62
	end
	expect(
		"drone_authority",
		#CollectionService:GetTagged("Drone") == 0
			and ReplicatedStorage:FindFirstChild("DroneState") ~= nil
			and historyBounded
			and DroneService.sentTime(0 / 0, 0) == nil
			and DroneService.sentTime("1", 0) == nil
			and DroneService.sentTime(1, 2) == nil,
		"a Drone part exists on the server, DroneState is missing, or sentTime accepted a bad claim"
	)

	-- Swing carries the packet pair the client drew; a fraction past 1 is out.
	local aim = Vector3.new(0, 0, -1)
	local seenOk = RemoteGuard.check("Swing", player, { Vector3.zero, aim, 5, 0.5 }, 4)
	local seenBad = RemoteGuard.check("Swing", player, { Vector3.zero, aim, 5, 2 }, 4)
	expect(
		"swing_seen_args",
		seenOk and not seenBad,
		string.format("ok=%s bad=%s", tostring(seenOk), tostring(seenBad))
	)

	-- Crawler sensing runs on the SenseWorker Actors (m15). A crawler with
	-- no pinned target, and a LoadBot model 18 studs away while LoadTest is
	-- true, must turn to Chase within a few ticks. The crawler stands in
	-- the empty north-west corner, like the crawler_path check.
	local actors = ServerScriptService:FindFirstChild("SenseActors")
	local actorCount = if actors then #actors:GetChildren() else 0
	local crawlerSpot = Vector3.new(-36, 2.5, 38)
	local bot = Instance.new("Model")
	bot.Name = "SenseTestBot"
	local botRoot = Instance.new("Part")
	botRoot.Name = "HumanoidRootPart"
	botRoot.Anchored = true
	botRoot.CanCollide = false
	botRoot.Position = Vector3.new(-36, 3, 20)
	botRoot.Parent = bot
	Instance.new("Humanoid").Parent = bot
	bot.Parent = workspace
	CollectionService:AddTag(bot, "LoadBot")
	workspace:SetAttribute("LoadTest", true)
	local sensor = CrawlerService.spawnForTest(crawlerSpot, crawlerSpot)
	local sensorRoot = sensor.PrimaryPart
	if sensorRoot ~= nil then
		sensorRoot:SetAttribute("TestTarget", nil)
	end
	local chased = helpers.waitFor(3, function()
		return sensorRoot ~= nil and sensorRoot:GetAttribute("State") == "Chase"
	end)
	workspace:SetAttribute("LoadTest", nil)
	sensor:Destroy()
	bot:Destroy()
	expect(
		"crawler_sense",
		actorCount == 8 and chased,
		string.format("SenseActors has %d Actors (want 8); crawler chased a LoadBot: %s", actorCount, tostring(chased))
	)
end
