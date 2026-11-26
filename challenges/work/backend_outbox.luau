--!strict

-- Starts from m14-ship.
-- Learner file. The pure rules behind a game server that posts round
-- summaries to your own backend with HttpService and keeps playing when
-- that backend is down.
--   shouldRetry(status): status is the HTTP status code, or nil when
--   RequestAsync threw (a timeout, a refused connection, a name that does
--   not resolve). Retry on nil, 408, 429 and every 5xx. Never retry any
--   other 4xx, and never retry a 2xx (it worked).
--   backoff(attempt, baseSeconds, capSeconds): seconds to wait before retry
--   number attempt: base, then twice that, then four times, and so on,
--   never above capSeconds. An attempt below 1 counts as 1.
--   push(queue, item, maxSize): add item to the end of queue. If the queue
--   is then longer than maxSize, drop the oldest items from the front until
--   it fits. Returns how many items were dropped.
--   underLimit(sentAt, now, limit, windowSeconds): sentAt holds the times
--   of earlier requests. Count the ones newer than now - windowSeconds and
--   return true while that count is below limit.
--   summary(round): the body for one finished round. Keep only id, endedAt,
--   roundSeconds and playerCount (the number of players). Never copy a
--   player's name or UserId.
-- Do not edit http-and-secrets.luau.

export type PlayerInfo = {
	UserId: number,
	Name: string,
}

export type Round = {
	id: string,
	endedAt: number,
	roundSeconds: number,
	players: { PlayerInfo },
}

export type Summary = {
	id: string,
	endedAt: number,
	roundSeconds: number,
	playerCount: number,
}

local Outbox = {}

function Outbox.shouldRetry(status: number?): boolean
	return false
end

function Outbox.backoff(attempt: number, baseSeconds: number, capSeconds: number): number
	return 0
end

function Outbox.push<T>(queue: { T }, item: T, maxSize: number): number
	return 0
end

function Outbox.underLimit(sentAt: { number }, now: number, limit: number, windowSeconds: number): boolean
	return true
end

function Outbox.summary(round: Round): Summary
	return {
		id = "",
		endedAt = 0,
		roundSeconds = 0,
		playerCount = 0,
	}
end

return Outbox
