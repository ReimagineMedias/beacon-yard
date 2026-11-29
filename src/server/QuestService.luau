--!strict

-- The quest board and the daily streak (m16), the retention lesson's game
-- half. The pool is data/quests.json; the rules are Quests (the
-- retention-design challenge, finished):
--
--   Each UTC day the board draws three different dailies from the pool
--   with pickDailies, the same three for everyone that day. Each UTC week
--   it draws one weekly. The slots, the two keys and the streak are saved
--   in the profile (dailySlots, weeklySlot, questDayKey, questWeekKey,
--   streak), so the claimed flag commits in the same write as the coins.
--
--   Progress comes from the gameplay hooks. CoinService, CombatService,
--   CrawlerService, CoopService and UpgradeService call GameEvents.fire,
--   and RoundService reaches it through DrillDirector.afterDrill (a drill
--   survived). GameEvents stays the transport, so those services do not
--   need to know quests exist. A finished quest pays when the player claims
--   it (ClaimQuest remote), once, through DataService.addCoins.
--
--   The streak counts days played in a row. A day counts on the player's
--   first drill survived of the UTC day (the drill_survived GameEvent), not
--   on join, so opening the game and leaving never keeps it alive. Joining
--   only refreshes the board and sends the state. Missing one day uses a
--   grace day (at most one a week) instead of resetting it. Each day the
--   streak grows pays a small StreakBonus (a TimedReward coin source).
--
-- Custom events: quest_completed and quest_claimed (field: the quest id),
-- and streak_updated (value: the new count, field: the outcome, such as
-- grace_used). Coin sources: DailyQuest, WeeklyQuest and StreakBonus. The client sees the board through PlayerState (quests,
-- streak, streakGraceReady) and shows it in QuestGui.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local LiveFlags = require(Shared:WaitForChild("LiveFlags"))
local Quests = require(Shared:WaitForChild("Quests"))
local Types = require(Shared:WaitForChild("Types"))

local Analytics = require(script.Parent.Analytics)
local DataMigration = require(script.Parent.DataMigration)
local DataService = require(script.Parent.DataService)
local GameEvents = require(script.Parent.GameEvents)
local PlayerState = require(script.Parent.PlayerState)
local RemoteGuard = require(script.Parent.RemoteGuard)
local Remotes = require(script.Parent.Remotes)
local FlagService = require(script.Parent.FlagService)

type QuestDef = Quests.QuestDef
type QuestSlot = DataMigration.QuestSlot
type ProfileData = DataMigration.ProfileData

local QuestService = {}
QuestService.deps = { "Analytics", "DataService", "FlagService", "PlayerState", "RemoteGuard", "Remotes" }

-- A day the streak grows pays STREAK_BONUS_PER_DAY coins for each day of
-- the streak, up to STREAK_BONUS_CAP_DAYS days (so at most 14 coins).
local STREAK_BONUS_PER_DAY = 2
local STREAK_BONUS_CAP_DAYS = 7

local started = false

local function defs(): ({ QuestDef }, { QuestDef }, { [string]: QuestDef }, { [string]: string })
	local daily: { QuestDef } = {}
	local weekly: { QuestDef } = {}
	local byId: { [string]: QuestDef } = {}
	local labels: { [string]: string } = {}
	for _, row in Content.quests() do
		local def: QuestDef =
			{ id = row.id, kind = row.kind, event = row.event, target = row.target, reward = row.reward }
		byId[row.id] = def
		labels[row.id] = row.label
		table.insert(if row.kind == "daily" then daily else weekly, def)
	end
	return daily, weekly, byId, labels
end

local function slotFor(def: QuestDef): QuestSlot
	return { id = def.id, progress = 0, target = def.target, reward = def.reward, claimed = false }
end

-- Brings the board up to date for `now` (unix seconds): three new dailies
-- on a new UTC day, a new weekly on a new UTC week. Returns true when it
-- changed anything.
function QuestService.refresh(data: ProfileData, now: number): boolean
	local daily, weekly = defs()
	local day = Quests.utcDay(now)
	local week = Quests.utcWeek(now)
	local changed = false
	if data.questDayKey ~= day then
		data.questDayKey = day
		data.dailySlots = {}
		for _, def in Quests.pickDailies(daily, day, Quests.DAILY_COUNT) do
			table.insert(data.dailySlots, slotFor(def))
		end
		changed = true
	end
	if data.questWeekKey ~= week then
		data.questWeekKey = week
		local picked = Quests.pickDailies(weekly, week, 1)[1]
		data.weeklySlot = if picked ~= nil then slotFor(picked) else nil
		changed = true
	end
	return changed
end

-- The slots a player can progress: the dailies, then the weekly.
local function slotsOf(data: ProfileData): { QuestSlot }
	local slots = table.clone(data.dailySlots)
	local weekly = data.weeklySlot
	if weekly ~= nil then
		table.insert(slots, weekly)
	end
	return slots
end

-- True when a missed day would still be forgiven today.
local function graceReady(data: ProfileData, today: number): boolean
	local last = data.streak.lastGraceDay
	return last == nil or today - last >= Quests.GRACE_COOLDOWN_DAYS
end

local function publish(player: Player, data: ProfileData)
	local _, _, _, labels = defs()
	local view: { Types.QuestView } = {}
	for index, slot in slotsOf(data) do
		table.insert(view, {
			id = slot.id,
			label = labels[slot.id] or slot.id,
			kind = if index <= #data.dailySlots then "daily" else "weekly",
			progress = slot.progress,
			target = slot.target,
			reward = slot.reward,
			claimed = slot.claimed,
		})
	end
	PlayerState.set(player, "quests", view)
	PlayerState.set(player, "streak", data.streak.count)
	PlayerState.set(player, "streakGraceReady", graceReady(data, Quests.utcDay(os.time())))
end

local function profileOf(player: Player): ProfileData?
	local data = DataService.tryGet(player)
	if data == nil then
		return nil
	end
	if QuestService.refresh(data, os.time()) then
		publish(player, data)
	end
	return data
end

-- Counts one game event towards every open quest that listens for it, and
-- logs quest_completed for each slot it finishes.
function QuestService.record(player: Player, event: string, amount: number)
	local data = profileOf(player)
	if data == nil then
		return
	end
	local _, _, byId = defs()
	local slots = slotsOf(data)
	local wasOpen: { [QuestSlot]: boolean } = {}
	for _, slot in slots do
		wasOpen[slot] = not slot.claimed and slot.progress < slot.target
	end
	Quests.recordProgress(slots, byId, event, amount)
	for _, slot in slots do
		if wasOpen[slot] and slot.progress >= slot.target then
			Analytics.log(player, "quest_completed", slot.reward, { slot.id })
		end
	end
	publish(player, data)
end

-- Pays a finished quest once. Returns the coins paid (0 when not ready).
function QuestService.claim(player: Player, questId: string): number
	-- Kill switch (m17): quests_enabled = false pauses claims; progress
	-- keeps counting, so nothing is lost.
	if not FlagService.enabled("quests") then
		Remotes.get("Feedback"):FireClient(player, "deny", LiveFlags.pausedMessage("quests"))
		return 0
	end
	local data = profileOf(player)
	if data == nil then
		return 0
	end
	for _, slot in slotsOf(data) do
		if slot.id == questId then
			local ok, reward = Quests.claimQuest(slot)
			if not ok then
				return 0
			end
			local balance = DataService.addCoins(player, reward)
			Analytics.coinSource(
				player,
				reward,
				balance,
				Enum.AnalyticsEconomyTransactionType.Gameplay.Name,
				if slot == data.weeklySlot then "WeeklyQuest" else "DailyQuest"
			)
			Analytics.log(player, "quest_claimed", reward, { slot.id })
			Remotes.get("Feedback"):FireClient(player, "coin", string.format("+%d", reward))
			publish(player, data)
			return reward
		end
	end
	return 0
end

-- Advances the daily streak for a day played. Called on the player's
-- drill_survived events, so only the first one each UTC day moves it (the
-- rest return "same_day"). Returns the outcome ("started", "same_day",
-- "incremented", "grace_used" or "reset").
function QuestService.visit(player: Player, now: number): string
	local data = DataService.tryGet(player)
	if data == nil then
		return "none"
	end
	local nextState, outcome = Quests.advanceStreak(data.streak, Quests.utcDay(now))
	data.streak = { count = nextState.count, lastDay = nextState.lastDay, lastGraceDay = nextState.lastGraceDay }
	if outcome ~= "same_day" then
		Analytics.log(player, "streak_updated", nextState.count, { outcome })
	end
	if outcome == "grace_used" then
		Remotes.get("Feedback"):FireClient(player, "toast", "You missed a day. Your streak is safe this time.")
	end
	-- The StreakBonus: a day the streak grew pays coins. The quests_enabled
	-- kill switch pauses it with the quest rewards.
	if (outcome == "incremented" or outcome == "grace_used") and FlagService.enabled("quests") then
		local bonus = STREAK_BONUS_PER_DAY * math.min(nextState.count, STREAK_BONUS_CAP_DAYS)
		local balance = DataService.addCoins(player, bonus)
		Analytics.coinSource(
			player,
			bonus,
			balance,
			Enum.AnalyticsEconomyTransactionType.TimedReward.Name,
			"StreakBonus"
		)
		Remotes.get("Feedback"):FireClient(player, "coin", string.format("+%d streak bonus", bonus))
	end
	publish(player, data)
	return outcome
end

local function join(player: Player)
	-- DataService creates leaderstats once the profile has loaded. Waiting
	-- for it means the streak and the board never miss a join because this
	-- PlayerAdded handler ran before DataService's.
	if player:WaitForChild("leaderstats", 30) == nil then
		return
	end
	local data = profileOf(player)
	if data ~= nil then
		publish(player, data)
	end
end

function QuestService.start()
	if started then
		return
	end
	started = true
	GameEvents.fired:Connect(function(player: Player, event: string, amount: number)
		QuestService.record(player, event, amount)
		if event == "drill_survived" then
			QuestService.visit(player, os.time())
		end
	end)
	RemoteGuard.connect("ClaimQuest", function(player: Player, questId: unknown)
		QuestService.claim(player, questId :: string)
	end)
	Players.PlayerAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		task.spawn(join, player)
	end
end

return QuestService
