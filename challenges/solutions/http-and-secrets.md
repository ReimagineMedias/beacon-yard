# HttpService and Secrets level 3: an outbox that survives a dead backend

Starts from `m14-ship`.

The check is `challenges/http-and-secrets.luau`. It is not part of the default suite. It sends no request, so it needs no secret, no backend and no **Allow HTTP Requests** setting. Edit `challenges/work/backend_outbox.luau`, not the test.

It checks the five rules a round-summary sender needs: which failures are worth a retry, how long to wait, a queue that cannot grow without limit, a sliding one-minute request budget (the external HTTP limit is 500 requests a minute per server), and a summary body that carries no player names or UserIds.

## Solution

`work/backend_outbox.luau`

```lua
function Outbox.shouldRetry(status: number?): boolean
	if status == nil then
		return true
	end
	return status == 408 or status == 429 or (status >= 500 and status <= 599)
end

function Outbox.backoff(attempt: number, baseSeconds: number, capSeconds: number): number
	local n = math.max(1, attempt)
	return math.min(capSeconds, baseSeconds * 2 ^ (n - 1))
end

function Outbox.push<T>(queue: { T }, item: T, maxSize: number): number
	table.insert(queue, item)
	local dropped = 0
	while #queue > maxSize do
		table.remove(queue, 1)
		dropped += 1
	end
	return dropped
end

function Outbox.underLimit(sentAt: { number }, now: number, limit: number, windowSeconds: number): boolean
	local recent = 0
	for _, t in sentAt do
		if t > now - windowSeconds then
			recent += 1
		end
	end
	return recent < limit
end

function Outbox.summary(round: Round): Summary
	return {
		id = round.id,
		endedAt = round.endedAt,
		roundSeconds = round.roundSeconds,
		playerCount = #round.players,
	}
end
```

A missing status means `RequestAsync` threw before any answer came back, so the backend may simply be down: try again later. 408 (timeout), 429 (too many requests) and 5xx (the server failed) can pass on a later try. Any other 4xx means the request itself is wrong, such as a bad key or a malformed body, and sending it again only burns budget. The backoff doubles from the base and stops at the cap, which is the 2, 4, 8 pattern the HttpService guide recommends. `push` drops from the front, so the newest rounds survive a long outage. The summary copies four fields by name instead of copying the round and deleting what it should not send, so a field added to the round later never leaks by accident.

Passes: `retry_transient`, `retry_final`, `retry_thrown`, `backoff_doubles`, `backoff_cap`, `backoff_floor`, `push_drops_oldest`, `push_keeps_when_room`, `push_shrinks`, `limit_below`, `limit_reached`, `limit_old_ignored`, `summary_fields`, `summary_no_player_data`.
