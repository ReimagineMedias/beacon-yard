# Marketing challenge solution

Starts from `m06-drone-wrench`.

Show this after you have tried. Edit only `challenges/marketing_work.luau`.

```lua
function Work.playThroughRate(stats: ThumbStats): number
	if stats.impressions <= 0 then
		return 0
	end
	return stats.qualifiedPlays / stats.impressions
end

function Work.leader(a: ThumbStats, b: ThumbStats, minImpressions: number): string
	if a.impressions < minImpressions or b.impressions < minImpressions then
		return "keep testing"
	end
	local rateA = Work.playThroughRate(a)
	local rateB = Work.playThroughRate(b)
	if rateA > rateB then
		return "a"
	elseif rateB > rateA then
		return "b"
	end
	return "keep testing"
end

function Work.personalizationReady(activeCount: number): boolean
	return activeCount >= 2 and activeCount <= 5
end

function Work.joinedFromCampaign(joinData: JoinData?, expected: string): boolean
	return joinData ~= nil and joinData.LaunchData == expected
end
```

A rate is plays over impressions, and a thumbnail nobody has seen has no rate yet, so it is 0 and never divides by zero. Nobody leads until both thumbnails have enough impressions: 999 impressions with 90 plays looks great and means little. The 2 to 5 range is the active set Roblox's thumbnail personalization accepts. `LaunchData` is not hidden, so treat a match as a hint for an onboarding message or a small perk, never as proof of who the player is.

In the game, `Players.PlayerAdded` would call `player:GetJoinData().LaunchData` and pass `{ LaunchData = ... }` to `joinedFromCampaign`. Beacon Yard has no campaign today, so nothing in `src/` calls this yet.

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges.marketing)
challenge.run(nil)
```

Passes: `rate_basic`, `rate_no_impressions`, `leader_b`, `leader_a`, `leader_too_few`, `leader_tie`, `active_none`, `active_one`, `active_two`, `active_five`, `active_six`, `campaign_match`, `campaign_other`, `campaign_no_data`, `campaign_nil`.
