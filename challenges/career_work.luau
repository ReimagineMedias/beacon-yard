--!strict

-- Starts from m06-drone-wrench.
-- Learner file. Money rules from the career lesson. Do not edit
-- career.luau.
--
-- Group payouts and Developer Exchange are plain arithmetic once you know
-- the rules. Get the arithmetic right before real Robux depend on it.

local Work = {}

export type Split = { [string]: number }

-- Percentages for each member. Valid when there is at least one member,
-- every share is above 0 and the shares add up to no more than 100.
function Work.splitValid(split: Split): boolean
	return true
end

-- One game's earnings, paid out like a group's recurring split.
-- Each member in gameSplit gets that percent of earned. What is left over
-- goes to the group split: each member in groupSplit gets that percent of
-- the leftover. Whatever is still left stays in the group balance.
-- Returns what each member received in total, and the group balance.
-- Members who appear in both tables get both amounts.
function Work.distribute(earned: number, gameSplit: Split, groupSplit: Split): (Split, number)
	return {}, earned
end

-- US dollars for a Developer Exchange request. The request must be at
-- least minRobux, or the answer is nil. rate is dollars per Robux.
function Work.devexUsd(requestRobux: number, rate: number, minRobux: number): number?
	return requestRobux * rate
end

return Work
