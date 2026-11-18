# Career challenge solution

Starts from `m06-drone-wrench`.

Show this after you have tried. Edit only `challenges/career_work.luau`.

```lua
function Work.splitValid(split: Split): boolean
	local total = 0
	local members = 0
	for _, share in split do
		if share <= 0 then
			return false
		end
		total += share
		members += 1
	end
	return members > 0 and total <= 100
end

function Work.distribute(earned: number, gameSplit: Split, groupSplit: Split): (Split, number)
	local paid: Split = {}
	local left = earned
	for member, percent in gameSplit do
		local amount = earned * percent / 100
		paid[member] = (paid[member] or 0) + amount
		left -= amount
	end
	local leftover = left
	for member, percent in groupSplit do
		local amount = leftover * percent / 100
		paid[member] = (paid[member] or 0) + amount
		left -= amount
	end
	return paid, left
end

function Work.devexUsd(requestRobux: number, rate: number, minRobux: number): number?
	if requestRobux < minRobux then
		return nil
	end
	return requestRobux * rate
end
```

The worked case is the Laser Maze example on Roblox's group payouts page: 1000 Robux, a game split of 40, 30 and 10 percent, and a group split of 20, 20 and 10 percent. The members first get 400, 300 and 100. The leftover 200 goes through the group split for 40, 40 and 20 more, and the last 100 stays in the group balance. `leftover` is saved before the second loop so the group percentages apply to the leftover, not to what is still unpaid halfway through.

`devexUsd` takes the rate and the minimum as arguments on purpose. At 2026-11-23 the standard rate is 0.0038 dollars per Earned Robux and the minimum request is 30,000, which is 114 dollars. Both can change, so read them from the official page, not from a constant in a contract.

Real payouts are whole Robux and Roblox rounds them its own way. This exercise uses exact percentages so the arithmetic is the point.

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges.career)
challenge.run(nil)
```

Passes: `valid_ok`, `valid_full`, `valid_over`, `valid_zero_share`, `valid_empty`, `laser_maze_members`, `laser_maze_balance`, `no_group_split`, `nothing_earned`, `devex_minimum`, `devex_below`, `devex_other_rate`.
