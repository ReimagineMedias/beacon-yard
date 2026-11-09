--!strict

-- Starts from m08-crawler.
-- Learner file for the crawler-backoff challenge. After a failed path the
-- crawler waits a fixed second before it tries again. Replace that with
-- exponential backoff: the wait doubles with each failure in a row, up to
-- a ceiling. challenges/crawler-backoff.luau asserts the numbers.
-- Do not edit crawler-backoff.luau.

local Work = {}

Work.BASE_SECONDS = 1
Work.MAX_SECONDS = 8

-- Seconds to wait before the next try, after `fails` failed paths in a
-- row. No failures means no wait. One failure waits BASE_SECONDS, two
-- wait twice that, and the wait never exceeds MAX_SECONDS.
function Work.backoff(_fails: number): number
	return Work.BASE_SECONDS
end

return Work
