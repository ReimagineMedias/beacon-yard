--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for the UI frameworks chapters: the React shop's reducer and
-- label function, tested without React or a player. Not part of the default
-- suite.

type State = {
	open: boolean,
	pending: string?,
	message: string?,
}

type Action = {
	type: string,
	item: string?,
	text: string?,
}

local Shop = require(script.Parent:WaitForChild("work"):WaitForChild("ui_react")) :: {
	reduce: (state: State, action: Action) -> State,
	label: (name: string, price: number, pending: string?, packReady: boolean) -> string,
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local function expect(ctx: ChallengeCtx?, name: string, ok: boolean, reason: string)
	if ctx ~= nil and ctx.expect ~= nil then
		ctx.expect(name, ok, reason)
		return
	end
	if ok then
		print("TEST PASS " .. name)
	else
		print("TEST FAIL " .. name .. ": " .. reason)
	end
end

return {
	name = "ui-react",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		-- Frozen states: a reducer that edits its input throws here.
		local closed = table.freeze({ open = false })
		local opened = Shop.reduce(closed, { type = "open" })
		expect(ctx, "open", opened.open == true and opened.pending == nil, "open should open the shop")
		expect(ctx, "open_is_new_table", opened ~= closed, "reduce must return a new table, not the old one")

		local frozenOpen = table.freeze({ open = true })
		local bought = Shop.reduce(frozenOpen, { type = "buy", item = "Speed" })
		expect(
			ctx,
			"buy_marks_pending",
			bought.pending == "Speed" and bought.open == true,
			"buy should keep the shop open and set pending"
		)

		local frozenBought = table.freeze({ open = true, pending = "Speed", message = "old" })
		local answered = Shop.reduce(frozenBought, { type = "feedback", text = "Not enough coins" })
		expect(
			ctx,
			"feedback_clears_pending",
			answered.pending == nil and answered.message == "Not enough coins" and answered.open == true,
			"feedback should clear pending and set the message"
		)

		local rebought =
			Shop.reduce(table.freeze({ open = true, message = "Not enough coins" }), { type = "buy", item = "Shield" })
		expect(
			ctx,
			"buy_clears_message",
			rebought.message == nil and rebought.pending == "Shield",
			"a new buy should clear the old message"
		)

		local shut = Shop.reduce(frozenBought, { type = "close" })
		expect(
			ctx,
			"close_clears_everything",
			shut.open == false and shut.pending == nil and shut.message == nil,
			"close should clear pending and the message"
		)

		local same = Shop.reduce(frozenBought, { type = "nonsense" })
		expect(ctx, "unknown_action", same == frozenBought, "an unknown action should return the same state")

		expect(
			ctx,
			"label_price",
			Shop.label("Speed", 25, nil, true) == "Speed\n25 coins",
			"got " .. Shop.label("Speed", 25, nil, true)
		)
		expect(
			ctx,
			"label_waiting",
			Shop.label("Shield", 40, "Shield", true) == "Shield\nWaiting",
			"got " .. Shop.label("Shield", 40, "Shield", true)
		)
		expect(
			ctx,
			"label_other_pending",
			Shop.label("Speed", 25, "Shield", true) == "Speed\n25 coins",
			"only the pending item says Waiting"
		)
		expect(
			ctx,
			"label_pack",
			Shop.label("CoinPack", 50, nil, true) == "Coin Pack\n50 coins",
			"got " .. Shop.label("CoinPack", 50, nil, true)
		)
		expect(
			ctx,
			"label_pack_off",
			Shop.label("CoinPack", 50, nil, false) == "Coin Pack\nset COIN_PACK_PRODUCT_ID",
			"got " .. Shop.label("CoinPack", 50, nil, false)
		)
	end,
}
