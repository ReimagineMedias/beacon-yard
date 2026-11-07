# Publishing challenge solution

Starts from `m06-drone-wrench`.

Show this after you have tried.

Publish the place to a new experience and leave it private. Put its universe id, start place id and Coin Pack product id in your `src/shared/Ids.local.luau`. Then edit `challenges/publishing_record.luau`. Read the ids from `Ids` instead of typing them twice, and mark the experience as not released. Players cannot join a private experience.

```lua
local Ids = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Ids"))

local Record = {
	name = "Beacon Yard",
	universeId = Ids.UNIVERSE_ID,
	placeId = Ids.PLACE_ID,
	productId = Ids.COIN_PACK_PRODUCT_ID,
	publicRelease = false,
}

function Record.playersCanJoin(): boolean
	return Record.publicRelease
end
```

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges.publishing)
challenge.run(nil)
```

`TEST PASS experience_name`, `ids_set`, `universe_id`, `place_id`, `product_id`, `not_released`, and `players_cannot_join`.
