# Lobby and teleport level 3: the lobby's rules

Starts from `m06-drone-wrench`. The lobby place arrives at `m11-two-places`, so this check is pure on purpose.

The check is `challenges/lobby-and-teleport.luau`. It is not part of the default suite and teleports nobody. Edit `challenges/work/teleport_data.luau`, not the test.

Three rules keep the lobby honest. Teleport data is visible to the client, so it only counts when its shape is exactly what the lobby sent. `TeleportAsync` moves at most 50 players per call, so a bigger group is split. And only some `TeleportResult` names are worth a retry: the sample in Roblox's docs retries `Failure`, waits longer for `Flooded`, and reports the rest.

## Solution

`work/teleport_data.luau`

```lua
function Teleport.matchId(data: unknown): string?
	if typeof(data) ~= "table" then
		return nil
	end
	local id = (data :: { [string]: unknown }).matchId
	if typeof(id) ~= "string" or #id < 1 or #id > 64 then
		return nil
	end
	if string.find(id, "^[%w%-]+$") == nil then
		return nil
	end
	return id
end

function Teleport.batches(players: { number }, size: number?): { { number } }
	local limit = math.max(1, math.floor(size or 50))
	local groups: { { number } } = {}
	local index = 1
	while index <= #players do
		table.insert(groups, table.move(players, index, math.min(index + limit - 1, #players), 1, {}))
		index += limit
	end
	return groups
end

function Teleport.shouldRetry(resultName: string): boolean
	return resultName == "Failure" or resultName == "Flooded"
end
```

`table.move` copies each slice into a new table, so the caller's list is not touched, even when it is frozen. A GUID from `HttpService:GenerateGUID(false)` is 36 letters, digits and dashes, which fits the 64-character rule. In the lobby, the server calls `matchId` on `player:GetJoinData().TeleportData` and ignores anything that returns nil, and wraps `TeleportAsync` in the retry loop only when `shouldRetry` says yes.

Passes: `match_id_valid`, `match_id_nil_data`, `match_id_not_table`, `match_id_missing`, `match_id_not_string`, `match_id_empty`, `match_id_bad_characters`, `match_id_too_long`, `match_id_longest`, `batch_fifty_is_one`, `batch_seventy_two`, `batch_hundred_one`, `batch_custom_size`, `batch_empty`, `batch_keeps_order`, `batch_leaves_input`, `retry_failure`, `retry_flooded`, `no_retry_invalid`, `no_retry_game_full`, `no_retry_unknown`.
