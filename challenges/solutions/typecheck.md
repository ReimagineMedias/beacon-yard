# Type checking in CI: break it on purpose

Starts from `m14-ship`. A checklist with no Luau test.

The point of a type check in CI is that you have seen it fail, and read what it says. Do these on a branch.

1. **Run it clean.** `rokit install`, `wally install`, then `bash scripts/typecheck.sh`. It prints `typecheck: src, tests and unit are clean` and exits 0.
2. **Break a type.** In `src/server/CrawlerBrain.luau`, change `CRAWLER_ATTACK_RANGE: number` in the `Config` cast to `CRAWLER_ATTACK_RANGE: string`. Run the script. It exits 1 and points at the comparison `distance <= Config.CRAWLER_ATTACK_RANGE`, with the file, line and column. Undo the change.
3. **Break a require.** In `src/client/ShopGui.luau`, change `require(script.Parent.ShopApp)` to `require(script.Parent.ShopAp)`. The checker does not know that name: the error is `Unknown require`, and every use of the module after it loses its types. A typo in a path is caught here, not at the first Play.
4. **Read a confusing one.** In `tests/init.luau`, find the `mixedIds` line. It is typed `{ unknown }` on purpose, because the test builds a list that mixes a number and a string. Change the type to plain `unknown` and run the script. The error is `Expected this to be 'number', but got 'string'`, pointing at the `"x"`, even though nothing in your code says `number`. The checker read the list from its first element, decided it was a list of numbers, and then refused the string. When a message does not match the line it points at, look at how the checker is reading the literal, and add an annotation that says what you meant. Put the type back.
5. **Push it.** Open a pull request with step 2's change left in. The `type check` job in CI fails with the same message. Revert the commit and it goes green.

What the checker does not do: it does not run the code, and it does not know what a remote sends, so every remote handler still starts by checking its arguments with `typeof`. `selene` finds style and mistakes the type system ignores, and the Jest specs and the Play tests find what neither of them can. A change should pass all four.

The older milestone tags do not pass the check. They were written before it existed, and fixing them would move published tags. `scripts/check-milestones.sh` therefore does not run it. Only `main` is held to it.
