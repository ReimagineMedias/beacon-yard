# Capstone part 2 solutions: cosmetic trail, localization and thumb targets

Starts from `m14-ship`.

Run `capstone_cosmetic_trail` in Studio Play from the server command bar with `game.ServerScriptService.RunGameTests:Invoke("capstone_cosmetic_trail", "capstone-cosmetic-trail")`. The Course Runner requires the test inside the server script's `require` cache.

---

## Project 3: Cosmetic pass trail and localized shop label (`capstone_cosmetic_trail`)

### 1. `src/server/PassService.luau`

Add a server-owned `"TrailPass"` attribute and attach a cosmetic `Trail` named `"PassTrail"` between two attachments on the character's `HumanoidRootPart`. Never touch `WalkSpeed`.

```lua
local TRAIL_ATTRIBUTE = "TrailPass"

local function applyTrailVisual(player: Player, enabled: boolean)
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local existing = root:FindFirstChild("PassTrail")
	if existing ~= nil and existing:IsA("Trail") then
		existing.Enabled = enabled
		return
	end
	if not enabled then
		return
	end

	local top = Instance.new("Attachment")
	top.Name = "TrailTop"
	top.Position = Vector3.new(0, 1, 0)
	top.Parent = root

	local bottom = Instance.new("Attachment")
	bottom.Name = "TrailBottom"
	bottom.Position = Vector3.new(0, -1, 0)
	bottom.Parent = root

	local trail = Instance.new("Trail")
	trail.Name = "PassTrail"
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Lifetime = 0.45
	trail.Color = ColorSequence.new(Color3.fromRGB(232, 184, 74))
	trail.Enabled = true
	trail.Parent = root
end

function PassService.hasTrail(player: Player): boolean
	return player:GetAttribute(TRAIL_ATTRIBUTE) == true
end

function PassService.setTrail(player: Player, owned: boolean)
	player:SetAttribute(TRAIL_ATTRIBUTE, owned)
	applyTrailVisual(player, owned)
end
```

Also connect `player.CharacterAdded` inside `PassService.start()` so a player who already has `TrailPass == true` gets their trail again after respawning.

### 2. `src/shared/ShopLabels.luau`

Add the English key to `SOURCE`:

```lua
["shop.trail"] = "Spark Trail",
```

### 3. `src/locale/Strings.csv`

Append the matching translation row so `LocalizationService.BeaconStrings` and `ShopLabels.source()` stay in sync:

```csv
shop.trail,Spark Trail,Name of the cosmetic trail pass in the shop.,,Spark Trail,Traînée d'étincelles,Estela de chispas
```

Expected Output:

- `TEST PASS trail_enabled`
- `TEST PASS trail_no_speed_bonus`
- `TEST PASS trail_disabled`
- `TEST PASS trail_label_source`
- `TEST PASS trail_locale_csv`

---

## Project 4: Thumb-sized shop buttons and three-device controls

### 1. Fix the 44px Close button in `src/client/ShopApp.luau`

At `m14-ship`, the four item buttons (`ShopButton`) are `84` pixels tall, but `Close` is `44` pixels tall (4 pixels below the 48x48 touch minimum):

```lua
Close = e("TextButton", {
	Size = UDim2.new(1, 0, 0, 48),
	-- keep the remaining properties
```

And raise the panel height on `Frame` from `636` to `640` so the layout fits with no clipping.

### 2. Pure rule check (`challenges/work/capstone_mobile.luau` and browser Run cell)

```lua
function Mobile.thumbOk(width: number, height: number): boolean
	return width >= 48 and height >= 48
end

function Mobile.wrenchBindings(): { string }
	return { "Touch", "F", "ButtonR2" }
end
```
