# React, level 2: "1 coin", not "1 coins"

Starts from `m09-react-shop`.

The check is `challenges/react-pluralize.luau`. `ShopLabels` is plain Luau, so it runs from either command bar:

```lua
require(game.ReplicatedStorage.GameTests.challenges["react-pluralize"]).run(nil)
```

Every sentence on a shop button is built in `src/shared/ShopLabels.luau`, not inside the React component. That is on purpose: a function from numbers to text is the easiest thing in the game to test and to change, and React only decides where the text goes.

`ShopLabels.item` already calls `price`, so the whole fix is in `price`:

```lua
function ShopLabels.price(price: number): string
	if price == 1 then
		return "1 coin"
	end
	return string.format("%d coins", price)
end
```

Zero stays "0 coins", because English pluralizes everything but one.

The wallet line (`ShopLabels.wallet`) and the Coin Pack line say "coins" without going through `price`. Route them through it too, so a wallet with one coin reads "You have 1 coin":

```lua
function ShopLabels.wallet(coins: number): string
	return "You have " .. ShopLabels.price(coins)
end
```

Then update the `shop_labels` assertions in `tests/init.luau` that spell the old wallet sentence. They still pass for 7 coins, so add one for 1.

In Play, nothing else changes. The component calls the same functions and React re-renders the button when the coin count does.
