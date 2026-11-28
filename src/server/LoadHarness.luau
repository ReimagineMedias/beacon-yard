--!strict

-- A load test you can run in one Studio Play session (m15). Every check
-- so far ran with one player and one drone; a live server has dozens. The
-- harness adds what a full server would add and measures each system's
-- milliseconds per frame against Config.FRAME_BUDGETS_MS (FrameBudget):
--
--   bots       R15 character models tagged LoadBot that walk between four
--              waypoints each. While the LoadTest workspace attribute is
--              true (the harness sets it, the game never does)
--              CrawlerService counts them as targets. Each frame the
--              harness also runs the per-player work a real player costs:
--              a PlayerState diff, a remote guard check (token bucket and
--              argument schema), a lag-compensated swing test, and the
--              drone stream's relevance and packing. That part is data
--              only.
--   crawlers   real crawlers from CrawlerService.spawnForTest. The harness
--              unpins their test target, so they sense the nearest bot on
--              the SenseWorker Actors and path-find to it.
--   Frame      the server's own work per frame: Stats.HeartbeatTime (the
--              time the task scheduler jobs took, in seconds) times 1000,
--              read on every Heartbeat. This is what has to fit in one
--              60 Hz frame. If Stats.HeartbeatTime cannot be read, Frame
--              falls back to the Heartbeat dt and the line says
--              "interval, not server work".
--   FrameInterval  the Heartbeat dt, the time between frames. It is
--              printed as info with no budget: at a 60 Hz cap it is about
--              16.7 ms even on an idle server, so it shows the pacing, not
--              the cost of the code.
--   CrawlerService  the scheduler's own time per tick on the main thread.
--              The sensing on the Actors is not in it.
--
-- Run it from the server command bar in Play:
--   game.ServerScriptService.RunLoadTest:Invoke(50, 40, 20)
-- (bots, crawlers, seconds). It prints the table, sets the LoadReport
-- attribute on the Server script, and removes the bots and crawlers.
-- Building the bot body needs the network (it asks for a default R15
-- rig). Bots cost no bandwidth: Network Stats needs real clients
-- (Studio's Test tab can start several).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArgSchema = require(Shared:WaitForChild("ArgSchema"))
local Config = require(Shared:WaitForChild("Config"))
local DronePacket = require(Shared:WaitForChild("DronePacket"))
local FrameBudget = require(Shared:WaitForChild("FrameBudget"))
local Relevance = require(Shared:WaitForChild("Relevance"))
local RewindBuffer = require(Shared:WaitForChild("RewindBuffer"))
local StateDiff = require(Shared:WaitForChild("StateDiff"))
local TokenBucket = require(Shared:WaitForChild("TokenBucket"))
local ZoneLayout = require(Shared:WaitForChild("ZoneLayout"))

local CrawlerService = require(script.Parent.CrawlerService)
local RemoteGuard = require(script.Parent.RemoteGuard)

export type Options = { bots: number, crawlers: number, seconds: number }

type Bot = {
	id: number,
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	route: { Vector3 },
	step: number,
	movedAt: number,
	state: { [string]: unknown },
	sent: { [string]: unknown },
}

type Samples = { [string]: { number } }

local YARD_HALF = 40
local WAYPOINTS = 4
-- A bot has reached a waypoint within this many studs.
local REACHED = 3
-- Humanoid:MoveTo gives up after a few seconds, so a walker asks again.
local REPEAT_SECONDS = 4
-- Lines shown with no budget and never over.
local INFORMATIONAL = { FrameInterval = true }

local LoadHarness = {}

local function randomPoint(random: Random, half: number): Vector3
	return Vector3.new(random:NextNumber(-half, half), 3, random:NextNumber(-half, half))
end

-- One default R15 body, cloned for every bot.
local function makeTemplate(): Model
	local description = Instance.new("HumanoidDescription")
	return Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
end

local function newBot(id: number, template: Model, parent: Instance, random: Random): Bot
	local model = template:Clone()
	model.Name = "LoadBot" .. id
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	humanoid.WalkSpeed = Config.WALK_SPEED
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local route: { Vector3 } = {}
	for _ = 1, WAYPOINTS do
		table.insert(route, randomPoint(random, YARD_HALF))
	end
	model:PivotTo(CFrame.new(route[1] + Vector3.new(0, 2, 0)))
	model.Parent = parent
	CollectionService:AddTag(model, "LoadBot")
	local state: { [string]: unknown } = {
		coins = random:NextInteger(0, 500),
		speedOwned = false,
		settings = { ReducedMotion = false, LargeText = false },
		zone = "Yard",
	}
	return {
		id = id,
		model = model,
		humanoid = humanoid,
		root = root,
		route = route,
		step = 1,
		movedAt = -math.huge,
		state = state,
		sent = StateDiff.copy(state),
	}
end

-- Sends a bot to its next waypoint when it gets there, and asks again
-- every few seconds.
local function steer(bot: Bot, now: number)
	local waypoint = bot.route[bot.step]
	local offset = bot.root.Position - waypoint
	if Vector3.new(offset.X, 0, offset.Z).Magnitude < REACHED then
		bot.step = bot.step % #bot.route + 1
		waypoint = bot.route[bot.step]
	elseif now - bot.movedAt < REPEAT_SECONDS then
		return
	end
	bot.movedAt = now
	bot.humanoid:MoveTo(waypoint)
end

local function record(samples: Samples, system: string, ms: number)
	local list = samples[system]
	if list == nil then
		list = {}
		samples[system] = list
	end
	table.insert(list, ms)
end

local function timed(samples: Samples, system: string, work: () -> ())
	local start = os.clock()
	work()
	record(samples, system, (os.clock() - start) * 1000)
end

-- The server's task scheduler time for the last frame, in seconds, or nil
-- when Stats.HeartbeatTime cannot be read.
local function heartbeatSeconds(): number?
	local ok, value = pcall(function()
		return Stats.HeartbeatTime
	end)
	if ok and typeof(value) == "number" then
		return value
	end
	return nil
end

-- Steps the data side of the load every Heartbeat for `seconds`, recording
-- each system's milliseconds in `samples`. Returns true when Frame had to
-- fall back to the Heartbeat dt.
local function measure(seconds: number, bots: { Bot }, samples: Samples): boolean
	local intervalOnly = heartbeatSeconds() == nil
	local swingSchema = RemoteGuard.RULES.Swing.schema
	local buckets = TokenBucket.keyed(RemoteGuard.RULES.Swing.burst, RemoteGuard.RULES.Swing.perSecond)
	local rewind = RewindBuffer.new()
	local recipientSet: { [number]: boolean } = {}
	local dronePosition = Vector3.new(0, 4, 18)
	local seq = 0
	local sinceStream = 0
	local frame = 0

	local connection = RunService.Heartbeat:Connect(function(dt: number)
		frame += 1
		local frameMs = FrameBudget.frameSample(heartbeatSeconds(), dt)
		record(samples, "Frame", frameMs)
		record(samples, "FrameInterval", dt * 1000)
		local now = workspace:GetServerTimeNow()
		dronePosition += Vector3.new(math.cos(now), 0, math.sin(now)) * Config.DRONE_SPEED * dt
		RewindBuffer.push(rewind, now, dronePosition)

		timed(samples, "BotMovement", function()
			local clock = os.clock()
			for _, bot in bots do
				steer(bot, clock)
			end
		end)

		-- Every bot's state changes a little; diff what a flush would send.
		timed(samples, "PlayerState", function()
			for _, bot in bots do
				if (frame + bot.id) % 6 == 0 then
					bot.state.coins = (bot.state.coins :: number) + 5
					local patches = StateDiff.diff(bot.sent, bot.state)
					StateDiff.apply(bot.sent, patches)
				end
			end
		end)

		-- Each bot swings about three times a second.
		timed(samples, "RemoteGuard+Swing", function()
			for _, bot in bots do
				if (frame + bot.id) % 20 == 0 then
					local origin = bot.root.Position + Vector3.new(0, 1.5, 0)
					local direction = dronePosition - origin
					if buckets:take(bot.id, os.clock()) and ArgSchema.check(swingSchema, { origin, direction }, 2) then
						local at = RewindBuffer.rewindTime(now, now - 0.1 - Config.DRONE_INTERP_DELAY)
						local center = RewindBuffer.at(rewind, at)
						if center ~= nil then
							RewindBuffer.rayHitsSphere(origin, direction.Unit * Config.WRENCH_RANGE, center, 2)
						end
					end
				end
			end
		end)

		sinceStream += dt
		if sinceStream >= 1 / Config.DRONE_STREAM_HZ then
			sinceStream = 0
			timed(samples, "DroneStream", function()
				local viewers: { Relevance.Viewer } = {}
				for _, bot in bots do
					table.insert(viewers, { id = bot.id, position = bot.root.Position, zone = "CentralYard" })
				end
				recipientSet = Relevance.recipients(
					{ position = dronePosition, zone = "CentralYard" },
					viewers,
					ZoneLayout.links,
					recipientSet
				)
				local recipients = 0
				for _ in recipientSet do
					recipients += 1
				end
				seq = (seq + 1) % 65536
				local packet = DronePacket.pack(seq, {
					{
						id = 1,
						x = dronePosition.X,
						y = dronePosition.Y,
						z = dronePosition.Z,
						yaw = 0,
						stunned = false,
					},
				})
				-- One FireClient per recipient in the game; here only
				-- the work before it.
				local _ = recipients + buffer.len(packet)
			end)
		end
	end)

	task.wait(seconds)
	connection:Disconnect()
	return intervalOnly
end

-- Runs the load for options.seconds, removes what it made, and returns
-- the budget table (FrameBudget.report: one line per system).
function LoadHarness.run(options: Options): { FrameBudget.SystemLine }
	local random = Random.new(15)
	local samples: Samples = {}
	local bots: { Bot } = {}
	local crawlers: { Model } = {}
	local intervalOnly = false
	local folder = Instance.new("Folder")
	folder.Name = "LoadTestBots"

	local ok, err = pcall(function()
		local template = makeTemplate()
		folder.Parent = workspace
		for id = 1, options.bots do
			table.insert(bots, newBot(id, template, folder, random))
		end
		template:Destroy()
		workspace:SetAttribute("LoadTest", true)
		CrawlerService.setProbe(function(ms: number)
			record(samples, "CrawlerService", ms)
		end)
		for _ = 1, options.crawlers do
			local crawler = CrawlerService.spawnForTest(randomPoint(random, 30), randomPoint(random, 30))
			-- spawnForTest pins a target. Unpin it, so the crawler senses the bots.
			if crawler.PrimaryPart ~= nil then
				crawler.PrimaryPart:SetAttribute("TestTarget", nil)
			end
			table.insert(crawlers, crawler)
		end
		intervalOnly = measure(options.seconds, bots, samples)
	end)

	CrawlerService.setProbe(nil)
	workspace:SetAttribute("LoadTest", nil)
	for _, crawler in crawlers do
		crawler:Destroy()
	end
	folder:Destroy()
	if not ok then
		error(err, 0)
	end
	local lines = FrameBudget.report(samples, Config.FRAME_BUDGETS_MS, INFORMATIONAL)
	if intervalOnly then
		for _, line in lines do
			if line.name == "Frame" then
				line.note = "interval, not server work"
			end
		end
	end
	return lines
end

function LoadHarness.format(lines: { FrameBudget.SystemLine }): string
	local rows = { "system  p50 ms  p95 ms  budget" }
	for _, line in lines do
		table.insert(
			rows,
			string.format(
				"%s  %.3f  %.3f  %s%s%s",
				line.name,
				line.p50,
				line.p95,
				if line.info == true
					then "info"
					elseif line.budget > 0 then string.format("%.2f", line.budget)
					else "none",
				if line.over then "  OVER" else "",
				if line.note ~= nil then "  (" .. line.note .. ")" else ""
			)
		)
	end
	return table.concat(rows, "\n")
end

return LoadHarness
