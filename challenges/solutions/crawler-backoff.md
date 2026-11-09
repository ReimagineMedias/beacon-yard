# Pathfinding, level 3: back off after failed paths

Starts from `m08-crawler`.

Edit `challenges/crawler_backoff_work.luau`. Leave `challenges/crawler-backoff.luau` alone. The check is pure Luau, so it needs no crawler and no Play session:

```lua
require(game.ReplicatedStorage.GameTests.challenges["crawler-backoff"]).run(nil)
```

## The function

The wait is `BASE_SECONDS` doubled once for every failure after the first, and never more than `MAX_SECONDS`:

```lua
function Work.backoff(fails: number): number
	if fails <= 0 then
		return 0
	end
	return math.min(Work.MAX_SECONDS, Work.BASE_SECONDS * 2 ^ (fails - 1))
end
```

Failures 1, 2, 3 and 4 give 1, 2, 4 and 8 seconds, and every failure after that stays at 8. `2 ^ n` is exponentiation in Luau, so no loop is needed.

## Wiring it into the game

A path that fails once is usually a target standing where the navigation mesh cannot reach, and it will fail again for a while. A fixed one-second retry makes the server compute a doomed path every second for every crawler. Backoff makes each retry rarer.

In `src/server/CrawlerService.luau`, add `failures: number` to the `Crawler` type (start it at 0), then:

```lua
-- In computePath, where the path fails:
crawler.failures += 1
crawler.pathFailed = true
crawler.retryAt = now + CrawlerBrain.backoff(crawler.failures)

-- Where it succeeds:
crawler.failures = 0
```

Put `backoff` in `CrawlerBrain` next to the other pure rules so it can be tested without a crawler. In `Config.luau`, replace `CRAWLER_RETRY_SECONDS` with `CRAWLER_BACKOFF_BASE_SECONDS` and `CRAWLER_BACKOFF_MAX_SECONDS`.

Look for `TEST PASS` on `backoff_none`, `backoff_first`, `backoff_doubles`, `backoff_reaches_cap` and `backoff_capped`.
