# UGC and avatar items level 3: a pre-upload accessory check

Starts from `m06-drone-wrench`.

The check is `challenges/ugc-avatars.luau`. It is not part of the default suite. You edit `challenges/work/accessory_check.luau`. The test builds accessories in memory, so no mesh, upload or asset id is needed. It runs from the command bar in Edit or Play:

```lua
require(game.ReplicatedStorage.GameTests.challenges["ugc-avatars"]).run(nil)
```

The rules come from the layered and rigid accessory specifications on the Creator Hub:

- A `MeshPart` named `Handle`.
- Layered clothing types (T-shirt, shirt, sweater, jacket, pants, shorts, dress or skirt, shoes) need a `WrapLayer`. A rigid hat does not.
- Tops attach at `BodyFrontAttachment`, bottoms at `WaistCenterAttachment`.
- `Material` is Plastic and `Transparency` is 0.
- No scripts and no extra parts inside the accessory.

## Sketch

`work/accessory_check.luau`

```lua
local AccessoryCheck = {}

local LAYERED = {
	TShirt = true,
	Shirt = true,
	Sweater = true,
	Jacket = true,
	Pants = true,
	Shorts = true,
	DressSkirt = true,
	LeftShoe = true,
	RightShoe = true,
}

local TOPS = { TShirt = true, Shirt = true, Sweater = true, Jacket = true }
local BOTTOMS = { Pants = true, Shorts = true, DressSkirt = true }

function AccessoryCheck.problems(accessory: Instance): { string }
	local problems: { string } = {}
	if not accessory:IsA("Accessory") then
		table.insert(problems, "not an Accessory")
		return problems
	end
	local handle = accessory:FindFirstChild("Handle")
	if handle == nil or not handle:IsA("MeshPart") then
		table.insert(problems, "no MeshPart named Handle")
		return problems
	end

	local kind = accessory.AccessoryType.Name
	if LAYERED[kind] and handle:FindFirstChildWhichIsA("WrapLayer") == nil then
		table.insert(problems, kind .. " is layered clothing and needs a WrapLayer")
	end

	local wanted = if TOPS[kind] then "BodyFrontAttachment" elseif BOTTOMS[kind] then "WaistCenterAttachment" else nil
	local attachment = handle:FindFirstChildWhichIsA("Attachment")
	if attachment == nil then
		table.insert(problems, "no body Attachment in the Handle")
	elseif wanted ~= nil and attachment.Name ~= wanted then
		table.insert(problems, string.format("%s needs %s, not %s", kind, wanted, attachment.Name))
	end

	if handle.Material ~= Enum.Material.Plastic then
		table.insert(problems, "Material is " .. handle.Material.Name .. ", not Plastic")
	end
	if handle.Transparency ~= 0 then
		table.insert(problems, "Transparency is " .. tostring(handle.Transparency) .. ", not 0")
	end

	for _, descendant in accessory:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") then
			table.insert(problems, "a script inside the accessory: " .. descendant.Name)
		elseif descendant:IsA("BasePart") and descendant ~= handle then
			table.insert(problems, "an extra part: " .. descendant.Name)
		end
	end
	return problems
end

return AccessoryCheck
```

Studio's own upload validation checks far more (triangle budget, cage vertices and UVs, mesh size per type), and it has the final word. This check catches the structural mistakes before you pay the upload fee.
