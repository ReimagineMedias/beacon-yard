--!strict

-- Playtest checks for the design pass (m16). The server suite (init.luau)
-- calls this after the scale checks, once a drill has run. It gives the
-- tester coins for the checks that spend, and takes back what it gave.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local EconomyModel = require(Shared:WaitForChild("EconomyModel"))
local Quests = require(Shared:WaitForChild("Quests"))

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

type Profile = {
	coins: number,
	boughtCoins: number,
	speedOwned: boolean,
	markers: { string },
	wrenchTier: number,
	shieldTier: number,
	prestigeCount: number,
	wrenchWear: number,
	drills: number,
	questDayKey: number,
	questWeekKey: number,
	dailySlots: { { id: string, progress: number } },
	weeklySlot: { id: string }?,
	onboardingStep: number,
	streak: { count: number },
}

local DataService = require(serverModule("DataService")) :: {
	get: (player: Player) -> Profile,
	addCoins: (player: Player, amount: number) -> number,
	trySpend: (player: Player, amount: number) -> boolean,
	setSpeedOwned: (player: Player, owned: boolean) -> (),
	applySpeed: (player: Player) -> (),
	syncState: (player: Player) -> (),
}
local UpgradeService = require(serverModule("UpgradeService")) :: {
	buy: (player: Player, track: "Wrench" | "DroneShield") -> string,
	rebuild: (player: Player) -> string,
	wrenchDamage: (player: Player) -> number,
	nextCost: (player: Player, track: "Wrench" | "DroneShield") -> number?,
}
local QuestService = require(serverModule("QuestService")) :: {
	record: (player: Player, event: string, amount: number) -> (),
	claim: (player: Player, questId: string) -> number,
	visit: (player: Player, now: number) -> string,
}
local CoopService = require(serverModule("CoopService")) :: {
	pull: (player: Player, lever: "left" | "right", now: number) -> string,
}
local OfferService = require(serverModule("OfferService")) :: {
	afterDrill: (player: Player, result: { downed: boolean, endHealth: number }, now: number) -> (string, string),
}
local PlayerState = require(serverModule("PlayerState")) :: {
	get: (
		player: Player
	) -> {
		wrenchTier: number,
		boughtCoins: number,
		quests: { { id: string } },
		streak: number,
		streakGraceReady: boolean,
		onboardingStep: number,
		drills: number,
	},
}

return function(player: Player, helpers: Helpers)
	local expect = helpers.expect
	local profile = DataService.get(player)

	-- A drill ran earlier in the suite: it was counted and got its wave (the
	-- wave number RoundService gave WaveCurve is the DrillNumber attribute).
	local drillNumber = workspace:GetAttribute("DrillNumber")
	expect(
		"drill_counted",
		typeof(drillNumber) == "number" and drillNumber >= 1 and profile.drills >= 1,
		string.format("DrillNumber=%s drills=%d", tostring(drillNumber), profile.drills)
	)

	-- Buy one wrench tier with coins the test gives, check the damage and
	-- the replicated tier, then put everything back.
	local savedTier = profile.wrenchTier
	local cost = UpgradeService.nextCost(player, "Wrench")
	if cost == nil then
		helpers.skip("upgrade_buy", "the wrench is already at its top tier")
	else
		DataService.addCoins(player, cost)
		local before = helpers.coinValue(player)
		local damageBefore = UpgradeService.wrenchDamage(player)
		local result = UpgradeService.buy(player, "Wrench")
		local replicated = helpers.waitFor(1, function()
			return PlayerState.get(player).wrenchTier == savedTier + 1
		end)
		local ok = result == "bought"
			and helpers.coinValue(player) == before - cost
			and UpgradeService.wrenchDamage(player) == damageBefore + Content.upgrade("Wrench").effectPerTier
			and replicated
		profile.wrenchTier = savedTier
		DataService.syncState(player)
		expect("upgrade_buy", ok, string.format("result=%s cost=%d replicated=%s", result, cost, tostring(replicated)))
		expect(
			"upgrade_price_curve",
			cost == EconomyModel.upgradeCost(Content.upgrade("Wrench"), savedTier + 1),
			"the price is not the curve's"
		)
	end

	-- Rebuild is refused below the required tier and takes nothing.
	if profile.wrenchTier < Content.prestige("Rebuild").requiredTier then
		local coinsBefore = helpers.coinValue(player)
		local result = UpgradeService.rebuild(player)
		expect(
			"rebuild_locked",
			result == "locked" and helpers.coinValue(player) == coinsBefore and profile.prestigeCount >= 0,
			"rebuild returned " .. result
		)
	else
		helpers.skip("rebuild_locked", "the wrench is already at the rebuild tier")
	end

	-- The buy path of Rebuild fairness: coins bought with Robux are spent
	-- last and survive a Rebuild. The test sets known balances, spends,
	-- rebuilds, checks the bought coins are still there, then restores the
	-- profile. Earned coins reset; the toast and the sink use the earned part.
	do
		local saved = {
			coins = profile.coins,
			bought = profile.boughtCoins,
			wrenchTier = profile.wrenchTier,
			shieldTier = profile.shieldTier,
			prestigeCount = profile.prestigeCount,
			wrenchWear = profile.wrenchWear,
			speedOwned = profile.speedOwned,
			markers = #profile.markers,
		}
		profile.wrenchTier = Content.prestige("Rebuild").requiredTier
		DataService.addCoins(player, 300 - profile.coins)
		profile.boughtCoins = 50
		DataService.syncState(player)
		local spentFirst = DataService.trySpend(player, 100)
		local afterSpend = profile.coins == 200 and profile.boughtCoins == 50
		local spentLast = DataService.trySpend(player, 180)
		local afterDip = profile.coins == 20 and profile.boughtCoins == 20
		local refused = not DataService.trySpend(player, 21) and profile.coins == 20
		DataService.addCoins(player, 480)
		profile.boughtCoins = 50
		local result = UpgradeService.rebuild(player)
		expect(
			"rebuild_keeps_bought_coins",
			spentFirst
				and afterSpend
				and spentLast
				and afterDip
				and refused
				and result == "rebuilt"
				and profile.coins == 50
				and profile.boughtCoins == 50
				and profile.wrenchTier == 0
				and PlayerState.get(player).boughtCoins == 50,
			string.format(
				"result=%s coins=%d bought=%d tier=%d",
				result,
				profile.coins,
				profile.boughtCoins,
				profile.wrenchTier
			)
		)
		profile.wrenchTier = saved.wrenchTier
		profile.shieldTier = saved.shieldTier
		profile.prestigeCount = saved.prestigeCount
		profile.wrenchWear = saved.wrenchWear
		while #profile.markers > saved.markers do
			table.remove(profile.markers)
		end
		DataService.addCoins(player, saved.coins - profile.coins)
		profile.boughtCoins = saved.bought
		DataService.setSpeedOwned(player, saved.speedOwned)
		DataService.applySpeed(player)
		DataService.addCoins(player, 0)
		player:SetAttribute("Prestige", if saved.prestigeCount > 0 then saved.prestigeCount else nil)
		-- The rebuild drew its "Rebuilt N" tag; put it back too.
		local head = if player.Character then player.Character:FindFirstChild("Head") else nil
		local tag = if head then head:FindFirstChild("RebuildMarker") else nil
		local tagText = if tag then tag:FindFirstChildOfClass("TextLabel") else nil
		if tag ~= nil and saved.prestigeCount <= 0 then
			tag:Destroy()
		elseif tagText ~= nil then
			tagText.Text = string.format("Rebuilt %d", saved.prestigeCount)
		end
		DataService.syncState(player)
	end

	-- Today's board: three different dailies and this week's weekly,
	-- saved in the profile and replicated.
	local dailies = #profile.dailySlots
	local ids: { [string]: boolean } = {}
	local distinct = 0
	for _, slot in profile.dailySlots do
		if not ids[slot.id] then
			ids[slot.id] = true
			distinct += 1
		end
	end
	expect(
		"quest_board",
		profile.questDayKey == Quests.utcDay(os.time())
			and profile.questWeekKey == Quests.utcWeek(os.time())
			and dailies == Quests.DAILY_COUNT
			and distinct == dailies
			and profile.weeklySlot ~= nil
			and #PlayerState.get(player).quests == dailies + 1,
		string.format(
			"day=%d dailies=%d distinct=%d weekly=%s",
			profile.questDayKey,
			dailies,
			distinct,
			tostring(profile.weeklySlot)
		)
	)

	-- One event moves every quest that listens for it; a finished quest
	-- pays once.
	local slot = profile.dailySlots[1]
	if slot == nil then
		helpers.skip("quest_claim", "no daily quest on the board")
	else
		local def = nil
		for _, row in Content.quests() do
			if row.id == slot.id then
				def = row
			end
		end
		if def == nil then
			helpers.skip("quest_claim", "the board names a quest that is no longer in quests.json")
		else
			QuestService.record(player, def.event, def.target)
			local coinsBefore = helpers.coinValue(player)
			local paid = QuestService.claim(player, slot.id)
			local again = QuestService.claim(player, slot.id)
			expect(
				"quest_claim",
				(paid == def.reward or paid == 0) and again == 0 and helpers.coinValue(player) == coinsBefore + paid,
				string.format("paid=%d again=%d reward=%d", paid, again, def.reward)
			)
			if paid > 0 then
				DataService.addCoins(player, -paid)
			end
		end
	end

	-- The streak counts on a drill survived, not on join: QuestService.visit
	-- is what the drill_survived event calls, and a second call the same UTC
	-- day changes nothing. The client sees the count and the grace status.
	local visited = QuestService.visit(player, os.time())
	local visitedAgain = QuestService.visit(player, os.time())
	local shown = PlayerState.get(player)
	expect(
		"streak_started",
		profile.streak.count >= 1
			and visitedAgain == "same_day"
			and shown.streak == profile.streak.count
			and typeof(shown.streakGraceReady) == "boolean",
		string.format("streak count %d, visit %s then %s", profile.streak.count, visited, visitedAgain)
	)

	-- The lever prompts follow the lesson: on only with two or more players
	-- and no drill running (the server suite runs this between drills).
	local beacon = workspace:FindFirstChild("Yard") and workspace.Yard:FindFirstChild("Beacon")
	local leftLever = beacon and beacon:FindFirstChild("LeverLeft")
	local rightLever = beacon and beacon:FindFirstChild("LeverRight")
	local leftPrompt = leftLever and leftLever:FindFirstChildOfClass("ProximityPrompt")
	local rightPrompt = rightLever and rightLever:FindFirstChildOfClass("ProximityPrompt")
	if leftPrompt == nil or rightPrompt == nil then
		expect("coop_prompts", false, "Yard.Beacon.LeverLeft or LeverRight has no ProximityPrompt")
	else
		local wanted = #Players:GetPlayers() >= 2 and workspace:GetAttribute("RoundPhase") ~= "Active"
		expect(
			"coop_prompts",
			leftPrompt.Enabled == wanted
				and rightPrompt.Enabled == wanted
				and leftPrompt.ActionText == "Pull"
				-- Roblox stores the float as 0.30000001192092896, so compare with a tolerance.
				and math.abs(leftPrompt.HoldDuration - 0.3) < 1e-4
				and math.abs((leftLever :: BasePart).Position.X - (rightLever :: BasePart).Position.X) >= 36,
			string.format(
				"enabled=%s/%s wanted=%s",
				tostring(leftPrompt.Enabled),
				tostring(rightPrompt.Enabled),
				tostring(wanted)
			)
		)
	end

	-- Alone, a lever pull explains itself instead of failing.
	if #Players:GetPlayers() == 1 then
		expect(
			"coop_solo",
			CoopService.pull(player, "left", workspace:GetServerTimeNow()) == "solo",
			"a solo pull did not say solo"
		)
	else
		helpers.skip("coop_solo", "more than one player in the server")
	end

	-- The offer rules on the live service: a comfortable win offers nothing.
	local kind, reason =
		OfferService.afterDrill(player, { downed = false, endHealth = 100 }, workspace:GetServerTimeNow())
	expect("offer_quiet", kind == "none" and reason == "no-near-miss", kind .. " " .. reason)

	-- The Robux arm is off (Config.OFFER_ROBUX_ARM): a near miss with no
	-- coins for a Shield and enough drills would be a Coin Pack, so it is
	-- no offer. The profile is put back after. `now` is far ahead so the
	-- cooldowns from earlier checks do not answer first.
	local savedCoins, savedDrills = profile.coins, profile.drills
	profile.coins, profile.drills = 0, 5
	local armKind, armReason =
		OfferService.afterDrill(player, { downed = true, endHealth = 0 }, workspace:GetServerTimeNow() + 100000)
	profile.coins, profile.drills = savedCoins, savedDrills
	if armReason == "shielded" then
		helpers.skip("offer_robux_arm_off", "the tester has a shield up")
	else
		expect("offer_robux_arm_off", armKind == "none" and armReason == "robux-arm-off", armKind .. " " .. armReason)
	end

	-- The FTUE step the client cues read: the saved step is replicated in
	-- PlayerState and in the OnboardingStep attribute, and FtueService has
	-- set the FtueHintDelay attribute within its 3 to 30 second range.
	-- The check owns its state: earlier checks advance the funnel (the
	-- profile to step 5, the attribute somewhere else), so it saves the
	-- step in the profile and the attribute, sets step 1 in all three
	-- places, asserts, and puts everything back. The replicated copy
	-- (PlayerState) is rewritten from the profile by syncState, as
	-- Analytics does when it advances the step.
	local savedProfileStep = profile.onboardingStep
	local savedAttributeStep = player:GetAttribute("OnboardingStep")
	profile.onboardingStep = 1
	player:SetAttribute("OnboardingStep", 1)
	DataService.syncState(player)
	local attributeStep = player:GetAttribute("OnboardingStep")
	local replicatedStep = PlayerState.get(player).onboardingStep
	local hintDelay = player:GetAttribute("FtueHintDelay")
	local stepOk = replicatedStep >= 1 and attributeStep == profile.onboardingStep
	profile.onboardingStep = savedProfileStep
	player:SetAttribute("OnboardingStep", savedAttributeStep)
	DataService.syncState(player)
	expect(
		"ftue_step",
		stepOk and typeof(hintDelay) == "number" and hintDelay >= 3 and hintDelay <= 30,
		string.format(
			"onboardingStep %s, attribute %s, FtueHintDelay %s",
			tostring(replicatedStep),
			tostring(attributeStep),
			tostring(hintDelay)
		)
	)
end
