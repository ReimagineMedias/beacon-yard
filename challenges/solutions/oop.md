# Objects (oop), level 3

Starts from `m06-drone-wrench`.

Show this after you have tried.

Edit `challenges/oop_work.luau`. Leave `challenges/oop.luau` alone.

The class keeps one table of methods. `new` makes a small table per object and attaches `Cooldown` as its metatable, so every object shares `ready` and `use`. Each object stores its own `gap` and `last`.

```lua
function Cooldown.new(gap: number): Cooldown
	local self = setmetatable({} :: { gap: number, last: number? }, Cooldown)
	self.gap = gap
	self.last = nil
	return self
end

function Cooldown.ready(self: Cooldown, now: number): boolean
	return self.last == nil or now - self.last >= self.gap
end

function Cooldown.use(self: Cooldown, now: number): boolean
	if not self:ready(now) then
		return false
	end
	self.last = now
	return true
end
```

`use` records the time only when it allows the action. A refused use must not move `last`, or a player who keeps clicking would never get through.

During Play (server or client), or from the command bar:

```lua
require(game.ReplicatedStorage.GameTests.challenges.oop).run()
```

Look for `TEST PASS` on `oop_new`, `oop_metatable`, `oop_shared_methods`, `oop_first_use`, `oop_too_soon`, `oop_ready_no_record`, `oop_gap_over`, `oop_refused_not_recorded`, `oop_ready_after` and `oop_independent`.
