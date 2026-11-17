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

## Four ways to turn CI red (the m13 lesson's level 3)

Starts from `m13-art-pass`. The lint job above is one of four checks; the lesson asks you to break each one on purpose, read the message and fix it. The grader is each command's exit code. Do them one at a time and clean up after each.

1. **Format.** Create `src/shared/Messy.luau` with `local  x   =  1` and `return   x`. `stylua --check .` prints a diff and exits 1. Run `stylua src/shared/Messy.luau`, check again (exit 0), then delete the file.
2. **Lint.** The Selene probe above. `selene src tests` prints `warning[unused_variable]` and exits 1. Delete the probe.
3. **Id guard.** A new file under `src/shared` that assigns a nine-digit number to a local (the digits one to nine in order will do). `node scripts/check-ids.mjs` names the file, the line and the number, and exits 1. Delete the file. This page does not spell the number out, because the guard also scans Markdown.
4. **Build.** In `default.project.json`, change `src/loading` to a folder that does not exist. `rojo build default.project.json -o build/beacon-yard.rbxlx` (after `mkdir -p build`) says the `$path` could not be turned into an Instance, and exits 1. Restore the file with `git checkout default.project.json`.

At the end, all four commands exit 0 and `git status` shows nothing to commit. Do not commit any probe, and do not force-push.
