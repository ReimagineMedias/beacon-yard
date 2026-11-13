# Multi-place, level 2: a third place

Starts from `m11-two-places`.

The check is `challenges/place-role.luau`. `PlaceRole` is plain Luau, so it runs from either command bar:

```lua
require(game.ReplicatedStorage.GameTests.challenges["place-role"]).run(nil)
```

A role is a function of the place id and the ids you configured. Adding a place means one more id, one more answer, and one more branch in the boot script.

1. In `src/shared/PlaceRole.luau`, widen the type and take an optional fourth argument:

```lua
export type Role = "Lobby" | "Match" | "Practice" | "Solo"

function PlaceRole.resolve(placeId: number, lobbyId: number, yardId: number, practiceId: number?): Role
	if lobbyId <= 0 or yardId <= 0 then
		return "Solo"
	end
	if placeId == lobbyId then
		return "Lobby"
	end
	if placeId == yardId then
		return "Match"
	end
	if practiceId ~= nil and practiceId > 0 and placeId == practiceId then
		return "Practice"
	end
	return "Solo"
end
```

The first check is the important one. A practice place with no lobby to return to would be as broken as a match with none, so it stays `Solo` until the lobby and yard ids are set. The `practiceId ~= nil` check keeps every old three-argument call working.

2. In `src/shared/Ids.luau` and `Ids.local.example.luau`, add `PRACTICE_PLACE_ID = 0`, and pass it from `PlaceRole.current`.

3. In `src/server/init.server.luau`, a `Practice` server is the yard without the match logic, so it already falls into the `else` branch with the other two. Nothing more is needed there until you want it to behave differently.

4. Create the place the way the README describes for the yard: publish the same built place file as a new place in the experience, then put its id in `Ids.local.luau`.

`PlaceRole.current()` reads `game.PlaceId`, which is different in every place of an experience, so one script can boot all of them.
