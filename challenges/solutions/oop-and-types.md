# Types, level 3

Starts from `m06-drone-wrench`.

`pcall` returns two values. Keep both, and record whether the store exists. On a published place, with Studio access to API services, the attribute should become true during `DataService.start`.

In `getStore` inside `src/server/DataService.luau`, immediately after the `pcall` and before either branch returns:

```lua
local ok, result = pcall(function()
	return DataStoreService:GetDataStore(Config.DATASTORE_NAME)
end)
workspace:SetAttribute("DataStoreOpen", ok and result ~= nil)
if not ok then
	store = nil
	warnOnce("DataStore unavailable (" .. tostring(result) .. "). Profiles stay in server memory for this session.")
	return nil
end
```

Leave the existing warning in place. `result` is the error text when `ok` is false, and the DataStore when `ok` is true.

During Play on a published place:

```lua
require(game.ReplicatedStorage.GameTests.challenges["oop-and-types"]).run()
```

Output should contain `TEST PASS oop_datastore_open`.
