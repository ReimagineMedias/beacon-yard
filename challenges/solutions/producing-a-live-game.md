# Producing a live game level 3: cut the roadmap, write the verdict

Starts from `m14-ship`.

The check is `challenges/producing-a-live-game.luau`. It is not part of the default suite, needs no playtest, no published place and no Creator Hub data: every number is written into the test. Edit `challenges/work/launch_plan.luau`, not the test.

Run it in Studio from the server command bar while the game is playing:

```lua
game.ServerScriptService.RunGameTests:Invoke("producing-a-live-game", "producing-roadmap-verdict")
```

The roadmap in the test is the one from the lesson: three must tasks (crash fixes 10 days, the guided first minute 12, the Scrap Rush weekend 8) and four others in priority order. The targets are the ones written before the closed playtest: at least 30 players, D1 of 0.25, D7 of 0.08 and a crash rate of at most 0.02.

## Solution

`work/launch_plan.luau`

```lua
function Plan.cut(tasks: { Task }, capacityDays: number): { string }?
	local mustDays = 0
	for _, task in tasks do
		if task.must then
			mustDays += task.days
		end
	end
	if mustDays > capacityDays then
		return nil
	end

	local left = capacityDays - mustDays
	local keep: { [Task]: boolean } = {}
	for _, task in tasks do
		if task.must then
			keep[task] = true
		elseif task.days <= left then
			keep[task] = true
			left -= task.days
		end
	end

	local kept = {}
	for _, task in tasks do
		if keep[task] then
			table.insert(kept, task.name)
		end
	end
	return kept
end

function Plan.rate(part: number, whole: number): number
	if whole <= 0 then
		return 0
	end
	return part / whole
end

function Plan.verdict(playtest: Playtest, targets: Targets): (string, { string })
	if playtest.players < targets.minPlayers then
		return "not enough data", { "players" }
	end
	if targets.d7 ~= nil and playtest.returnedD7 == nil then
		return "not enough data", { "d7" }
	end

	local reasons = {}
	if Plan.rate(playtest.crashedSessions, playtest.sessions) > targets.maxCrashRate then
		table.insert(reasons, "crash")
	end
	if Plan.rate(playtest.returnedD1, playtest.players) < targets.d1 then
		table.insert(reasons, "d1")
	end
	local d7Target = targets.d7
	local returnedD7 = playtest.returnedD7
	if d7Target ~= nil and returnedD7 ~= nil and Plan.rate(returnedD7, playtest.players) < d7Target then
		table.insert(reasons, "d7")
	end

	if #reasons > 0 then
		return "no-go", reasons
	end
	return "go", {}
end
```

`cut` reserves the must days first, so a must late in the list is never squeezed out by a smaller task above it. Then it walks the list once, keeps every other task that still fits and skips the rest without stopping, because a small task further down can still fit after a big one is skipped. The second loop returns the names in roadmap order. When the musts alone are over capacity it returns `nil`: the code cannot decide whether to cut a must or move the date, so it hands that decision back to a person.

`verdict` checks the amount of data before it checks any target. Thirty players is a floor the team picked in advance, and a week that has not ended has no D7 yet. Both are "not enough data", not "no-go". The comparisons are strict (`>` for the crash rate, `<` for retention), so a value exactly on the target passes.

Passes: `cut_skips_and_continues`, `cut_exact_fit`, `cut_musts_only`, `cut_musts_too_big`, `cut_must_reserved_first`, `cut_empty`, `rate_quarter`, `rate_empty`, `verdict_too_few`, `verdict_d7_unknown`, `verdict_go`, `verdict_crash`, `verdict_all_reasons`, `verdict_edges_pass`, `verdict_no_d7_target`.
