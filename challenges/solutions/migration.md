# ProfileStore, level 2: coins saved as text

Starts from `m10-memory`.

The check is `challenges/migration.luau`. `DataMigration` makes no DataStore calls, so you can run the check straight from the server command bar:

```lua
require(game.ReplicatedStorage.GameTests.challenges.migration).run(nil)
```

Old records are data you do not control. A migration reads them defensively: every field is `unknown` until a check says otherwise. In `DataMigration.readLegacy`, turn a string into a number with `tonumber` before the existing checks:

```lua
local storedCoins = record.coins
if typeof(storedCoins) == "string" then
	storedCoins = tonumber(storedCoins)
end
if typeof(storedCoins) == "number" and storedCoins == storedCoins and storedCoins >= 0 and storedCoins < math.huge then
	coins = math.floor(storedCoins)
end
```

`tonumber("lots")` is nil, which fails the `typeof` check, so the coins stay 0. `"-3"` becomes -3 and fails the `>= 0` check. `"85.9"` becomes 85.9, and `math.floor` makes it 85.

The import still runs once per profile, because `apply` sets `legacyImported` first. Fixing the reader after some players were imported does not import them again. That would need a second flag and a second pass.
