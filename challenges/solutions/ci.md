# CI, level 3

Starts from `m06-drone-wrench`.

Show this only after you have a red lint job and a green follow-up. There is no Studio test. GitHub is the checker. Studio cannot see `.github/workflows/ci.yml`.

The `lint` job in `.github/workflows/ci.yml` runs `selene src tests` with no `continue-on-error`, so one Selene warning fails the workflow. Leave the job as it is.

## Cause one warning

Add `src/server/SeleneProbe.luau` and do not require it from `init.server.luau`:

```lua
--!strict

local SeleneProbe = {}

function SeleneProbe.touch(): number
	local forgotten = 1
	return 0
end

return SeleneProbe
```

`forgotten` is unused. Selene warns, and the default selene exit code is failure. Push a branch. The lint job should fail, and the workflow conclusion should be failure.

## Fix it

Delete `src/server/SeleneProbe.luau`. Push again. Lint should print 0 errors, 0 warnings, 0 parse errors, and the workflow conclusion should be success.

Do not change `COIN_VALUE`. Do not publish the experience. Do not force-push.
