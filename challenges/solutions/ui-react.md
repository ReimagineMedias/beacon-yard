# UI frameworks level 3: the shop's reducer and label

Starts from `m06-drone-wrench`.

The check is `challenges/ui-react.luau`. It is not part of the default suite and needs no React, no player and no Studio session. Edit `challenges/work/ui_react.luau`, not the test.

The test passes frozen tables to `reduce`, so a reducer that edits its input throws. That is the rule React relies on: it compares the old state with the new one, so the old one must stay as it was.

## Solution

`work/ui_react.luau`

```lua
function Shop.reduce(state: State, action: Action): State
	if action.type == "open" then
		return { open = true, pending = nil, message = nil }
	elseif action.type == "close" then
		return { open = false, pending = nil, message = nil }
	elseif action.type == "buy" then
		return { open = state.open, pending = action.item, message = nil }
	elseif action.type == "feedback" then
		return { open = state.open, pending = nil, message = action.text }
	end
	return state
end

function Shop.label(name: string, price: number, pending: string?, packReady: boolean): string
	if name == "CoinPack" then
		if not packReady then
			return "Coin Pack\nset COIN_PACK_PRODUCT_ID"
		end
		if pending == name then
			return "Coin Pack\nWaiting"
		end
		return string.format("Coin Pack\n%d coins", price)
	end
	if pending == name then
		return name .. "\nWaiting"
	end
	return string.format("%s\n%d coins", name, price)
end
```

Every branch builds a new table. The label order is: the Coin Pack's setup message first, then Waiting for the item that is pending, then the price. At `m09-react-shop` the same two functions sit next to the React components, and the components only call them.

Passes: `open`, `open_is_new_table`, `buy_marks_pending`, `feedback_clears_pending`, `buy_clears_message`, `close_clears_everything`, `unknown_action`, `label_price`, `label_waiting`, `label_other_pending`, `label_pack`, `label_pack_off`.
