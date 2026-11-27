--!strict

-- Lighting is a service, same as Players. Atmosphere, bloom, and color
-- correction live under Lighting and replicate, so every client sees one
-- dusk. Textured surfaces use MaterialVariants. A running server cannot
-- set MaterialVariant.BaseMaterial, so the variants have to be in the
-- place file: scripts/gen-assets.mjs writes them from your texture ids
-- and Rojo maps them into MaterialService. MapBuilder only names a slot.
-- A missing variant keeps the plain base material, so the yard still
-- reads without any upload. From m13 every variant is built from a CC0
-- texture set in assets/textures (ambientCG): rusted iron on the walls,
-- concrete on the floor and the shop, and metal plates on the walkway.

local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")

type Slot = "concrete" | "steel" | "asphalt" | "plate"

type SlotStyle = {
	material: Enum.Material,
	variant: string,
}

-- Each slot is a base material plus the MaterialVariant that textures it.
-- A variant applies only to parts of its own BaseMaterial, which is why
-- the floor gets its own variant of the concrete maps on Asphalt. The
-- templates are in assets/templates/materials.
local SLOTS: { [Slot]: SlotStyle } = {
	concrete = {
		material = Enum.Material.Concrete,
		variant = "beacon_yard_concrete",
	},
	steel = {
		material = Enum.Material.DiamondPlate,
		variant = "beacon_yard_rust",
	},
	asphalt = {
		material = Enum.Material.Asphalt,
		variant = "beacon_yard_floor",
	},
	plate = {
		material = Enum.Material.Metal,
		variant = "beacon_yard_plate",
	},
}

local WorldLook = {}
WorldLook.deps = {}

local function effect(className: string, name: string): Instance
	local existing = Lighting:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local created = Instance.new(className)
	created.Name = name
	created.Parent = Lighting
	return created
end

function WorldLook.start()
	local missing: { string } = {}
	for _, style in SLOTS do
		local variant = MaterialService:FindFirstChild(style.variant)
		if variant == nil or not variant:IsA("MaterialVariant") then
			table.insert(missing, style.variant)
		end
	end
	if #missing > 0 then
		table.sort(missing)
		warn(
			"[Ids] No MaterialVariant for "
				.. table.concat(missing, ", ")
				.. ", so those surfaces keep plain materials. Set the texture ids in Ids.local.luau and run node scripts/gen-assets.mjs."
		)
	end

	Lighting.ClockTime = 17.4
	Lighting.Brightness = 2.6
	Lighting.ExposureCompensation = 0.45
	Lighting.GeographicLatitude = 18
	Lighting.Ambient = Color3.fromRGB(92, 84, 104)
	Lighting.OutdoorAmbient = Color3.fromRGB(176, 132, 104)
	Lighting.EnvironmentDiffuseScale = 0.55
	Lighting.EnvironmentSpecularScale = 0.55
	Lighting.ShadowSoftness = 0.35
	Lighting.GlobalShadows = true

	local atmosphere = effect("Atmosphere", "BeaconAtmosphere") :: Atmosphere
	atmosphere.Density = 0.18
	atmosphere.Offset = 0.18
	atmosphere.Color = Color3.fromRGB(210, 168, 132)
	atmosphere.Decay = Color3.fromRGB(92, 64, 88)
	atmosphere.Glare = 0.22
	atmosphere.Haze = 0.75

	local bloom = effect("BloomEffect", "BeaconBloom") :: BloomEffect
	bloom.Intensity = 0.28
	bloom.Size = 18
	bloom.Threshold = 0.95

	local correction = effect("ColorCorrectionEffect", "BeaconColor") :: ColorCorrectionEffect
	correction.TintColor = Color3.fromRGB(255, 220, 196)
	correction.Contrast = 0.08
	correction.Saturation = 0.08
	correction.Brightness = 0.08

	local sky = Lighting:FindFirstChild("BeaconSky")
	local skybox = if sky and sky:IsA("Sky") then sky else Instance.new("Sky")
	skybox.Name = "BeaconSky"
	skybox.SunAngularSize = 16
	skybox.StarCount = 2500
	skybox.CelestialBodiesShown = true
	skybox.Parent = Lighting
end

function WorldLook.apply(part: BasePart, slot: Slot)
	local style = SLOTS[slot]
	part.Material = style.material
	local variant = MaterialService:FindFirstChild(style.variant)
	if variant ~= nil and variant:IsA("MaterialVariant") then
		part.MaterialVariant = style.variant
	end
end

return WorldLook
