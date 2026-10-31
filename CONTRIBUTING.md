# Contributing

Thanks for helping. Beacon Yard is a teaching repo, so a change has to keep the milestones readable as well as working.

## Ground rules

- Keep one new idea per milestone. A milestone diff should be small enough to read in one sitting.
- Every Luau file starts with a header comment that says what the file is for and why it works that way.
- Gameplay numbers live in `src/shared/Config.luau`. Account ids live in `src/shared/Ids.luau` and default to 0. Never commit a real id. The id guard (`node scripts/check-ids.mjs`) fails the build if one appears anywhere else.
- Coins, damage and purchases are decided on the server. The client only asks.
- No personal data in commits: no real user ids, usernames, machine paths or screenshots that show an account name.

## Before you open a pull request

Run the checks CI runs:

```sh
stylua .
selene src tests
node scripts/check-ids.mjs
rojo build -o beacon-yard.rbxlx
```

Then press Play in Studio and run the suite:

```lua
game.ServerScriptService.RunGameTests:Invoke()
```

Every line should be `TEST PASS` or `TEST SKIP`. Say in the pull request what you ran.

## Changing a milestone

Published tags never move. A fix to an old milestone goes on `main` and ships as a new tag such as `v2.1-m03`. If you rebuild the stack locally, run `bash scripts/check-milestones.sh` before you push, so every tag still passes.

## Sign-off

Sign off each commit (`git commit -s`) to certify the [Developer Certificate of Origin](https://developercertificate.org/).
