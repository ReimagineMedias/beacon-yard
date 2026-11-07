# Events and tasks, level 3

Starts from `m06-drone-wrench`.

Record the scheduler order on the live server. `task.spawn` runs before the caller continues. `task.defer` runs at the end of that resume. The attribute is written inside the deferred function so the string includes `defer`.

In `src/server/init.server.luau`, after `PolicyProbe.start()`:

```lua
local order: { string } = {}
task.defer(function()
	table.insert(order, "defer")
	workspace:SetAttribute("SchedulerOrder", table.concat(order, ","))
end)
task.spawn(function()
	table.insert(order, "spawn")
end)
table.insert(order, "now")
```

Do not `task.wait` between those three lines. Do not set the attribute before the deferred function runs.

During Play, after the place has booted:

```lua
require(game.ReplicatedStorage.GameTests.challenges["events-and-tasks"]).run()
```

Output should contain `TEST PASS events_scheduler_order`. The attribute value is `spawn,now,defer`.
