# Types (luau-types), level 3

Starts from `m06-drone-wrench`.

Show this after you have tried.

Edit `challenges/luau_types_work.luau`. Leave `challenges/luau-types.luau` alone.

`parseItem` receives `unknown`, so the checker will not let you return it as a `ShopItem` until you have compared it with each allowed string. Each `==` against a string literal narrows the value to that literal. Anything else, including a number, a table or the wrong capitalisation, falls through to `nil`. This is the same shape as `parsePhase` in `src/client/Hud.luau`.

```lua
function Work.parseItem(value: unknown): ShopItem?
	if value == "Speed" then
		return "Speed"
	elseif value == "Shield" then
		return "Shield"
	elseif value == "CoinPack" then
		return "CoinPack"
	end
	return nil
end
```

`firstWhere` is generic: `T` is whatever the list holds, so the predicate receives a `T` and the result is a `T?`. The function never looks inside the items, which is what lets it work for numbers and for tables.

```lua
function Work.firstWhere<T>(list: { T }, predicate: (T) -> boolean): T?
	for _, item in list do
		if predicate(item) then
			return item
		end
	end
	return nil
end
```

Check the behaviour during Play (server or client), or from the command bar:

```lua
require(game.ReplicatedStorage.GameTests.challenges["luau-types"]).run()
```

Look for `TEST PASS` on the eight `types_parse_*` checks and the three `types_first_*` checks.

Then check the types. With luau-lsp installed (see the lesson), run from the repository root:

```sh
rojo sourcemap default.project.json -o sourcemap.json
luau-lsp analyze --platform=roblox --sourcemap=sourcemap.json --definitions=globalTypes.d.luau challenges/luau_types_work.luau
```

It should print no errors for the file. A version that returns `value` directly from `parseItem` without the comparisons fails here, because `unknown` is not a `ShopItem`.
