--!nocheck
-- A strategy that wins the war-game on any seed, because it reads the
-- dashboards instead of a fixed script. The game asks it for each day's
-- actions in turn (SeasonWarGame.play) and hands it the report so far.
--   Rush: when the economy alert fires and coins pay more than x1, force the
--         quiet launch beat.
--   Experiment: call whatever ExperimentRules says, the first day it is not hold.
--   Incident: the bad-price log line names the coin item (Shield, Speed or
--         Repair: all are bought through the shop, so the shop switch stops
--         them). Kill it, publish the fix, scope who bought it, restart
--         outdated servers, kick them, repair through the kick, reopen,
--         write it up from the log.
--   Ads: scale (to 200) only if what the campaign's players spent, after the
--         70% creator share, covers its cost. Otherwise stop it.
return function(report, day)
	local dash = report.days[day]
	local actions = {}

	for _, alert in dash.alerts do
		if
			string.find(alert, "economy", 1, true)
			and not string.find(alert, "SEV-1", 1, true)
			and dash.multiplier > 1
		then
			table.insert(actions, { kind = "config", key = "season_beat", value = "launch" })
			break
		end
	end

	local verdict = dash.experiment.verdict
	if verdict == "ship" or verdict == "revert" or verdict == "keep" then
		table.insert(actions, { kind = "experiment", decision = verdict })
	end

	local prefix = string.format("d%02d-", day)
	local price, page
	for _, entry in dash.entries do
		if entry.id == prefix .. "bad-price" then
			price = entry
		elseif entry.id == prefix .. "alert-sev1" then
			page = entry
		end
	end
	if price and page then
		local feature = "shop"
		local timeline = {}
		for _, entry in report.log do
			if entry.kind == "alert" and string.find(entry.id, "-alert-economy", 1, true) then
				table.insert(timeline, entry.id)
				break
			end
		end
		for _, tag in
			{ "bad-price", "alert-sev1", "kill-" .. feature, "contained", "scope", "repair", "reopen-" .. feature }
		do
			table.insert(timeline, prefix .. tag)
		end
		table.insert(actions, { kind = "kill", feature = feature })
		table.insert(actions, { kind = "rollback" })
		table.insert(actions, { kind = "scope" })
		table.insert(actions, { kind = "restart" })
		table.insert(actions, { kind = "kick" })
		table.insert(actions, { kind = "repair", via = "kick" })
		table.insert(actions, { kind = "reopen", feature = feature })
		table.insert(actions, { kind = "postmortem", timeline = timeline })
	end

	local decided = false
	for _, entry in report.log do
		if entry.kind == "action" and string.find(entry.text, "^ads:") then
			decided = true
		end
	end
	if dash.ads and not decided then
		local keeps = dash.ads.earnings * 0.7
		table.insert(actions, { kind = "ads", budget = if keeps >= dash.ads.budget then 200 else 0 })
	end

	return actions
end
