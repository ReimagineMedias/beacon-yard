--!strict

-- Yard Zone: a Studio plugin for designers (m15). It edits the zones in
-- data/zones.json as boxes in the 3D view, so nobody types
-- coordinates. Build it with
--   rojo build plugin.project.json -o YardZone.rbxmx
-- and put the file in Studio's Plugins folder (Plugins tab > Plugins Folder).
--
--   Load      puts one transparent box per zone in Workspace.YardZones,
--             from the zones the plugin was built with.
--   Add       adds a box where the camera looks.
--   Export    reads every box, checks the rows with ContentSchema (the
--             same rules the game and CI use) and, when they pass, writes
--             the JSON to ServerStorage.YardZonesExport and the Output.
--             Paste it over src/shared/data/zones.json.
--
-- Every change goes through ChangeHistoryService, so Ctrl+Z undoes a Load
-- or an Add like any other edit. Each box carries its zone in attributes:
-- the box's Name is the id, Label and Landmark are attributes.

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = script:WaitForChild("Shared")
local ZoneExport = require(Shared:WaitForChild("ZoneExport"))

type ZoneRow = ZoneExport.ZoneRow

local zonesModule = Shared:WaitForChild("zones")
local SHIPPED = (require :: (Instance) -> unknown)(zonesModule) :: { ZoneRow }

local FOLDER_NAME = "YardZones"
local BOX_COLOR = Color3.fromRGB(70, 210, 230)
local LANDMARK_COLOR = Color3.fromRGB(214, 160, 48)

local function folder(): Folder
	local existing = workspace:FindFirstChild(FOLDER_NAME)
	if existing ~= nil and existing:IsA("Folder") then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = FOLDER_NAME
	created.Parent = workspace
	return created
end

local function makeBox(id: string, label: string, landmark: boolean, position: Vector3, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = id
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = true
	part.CanTouch = false
	part.Transparency = 0.8
	part.Color = if landmark then LANDMARK_COLOR else BOX_COLOR
	part.Material = Enum.Material.ForceField
	part.Size = size
	part.Position = position
	part:SetAttribute("Label", label)
	part:SetAttribute("Landmark", landmark)
	part.Parent = folder()
	return part
end

-- Runs change inside one undo step. Returns false when Studio is already
-- recording another change.
local function recorded(name: string, change: () -> ()): boolean
	local recording = ChangeHistoryService:TryBeginRecording(name)
	if recording == nil then
		warn("[YardZone] Studio is busy recording another change; try again")
		return false
	end
	-- xpcall, not pcall: change returns nothing, so pcall would give no
	-- second value to read the error from.
	local err = ""
	local ok = xpcall(change, function(message: unknown)
		err = tostring(message)
	end)
	ChangeHistoryService:FinishRecording(
		recording,
		if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel
	)
	if not ok then
		warn("[YardZone] " .. err)
	end
	return ok
end

local function load()
	recorded("Load yard zones", function()
		folder():ClearAllChildren()
		for _, zone in SHIPPED do
			makeBox(
				zone.id,
				zone.label,
				zone.landmark,
				Vector3.new(zone.center[1], zone.center[2], zone.center[3]),
				Vector3.new(zone.size[1], zone.size[2], zone.size[3])
			)
		end
	end)
end

local function add()
	recorded("Add yard zone", function()
		local camera = workspace.CurrentCamera
		local at = if camera ~= nil then camera.Focus.Position else Vector3.zero
		local count = #folder():GetChildren() + 1
		makeBox("NewZone" .. tostring(count), "New zone", false, at, Vector3.new(16, 8, 16))
	end)
end

-- The boxes as exporter input. A box without its attributes still exports
-- (label = its name), so the validator, not the plugin, has the last word.
local function readBoxes(): { ZoneExport.BoxInput }
	local boxes: { ZoneExport.BoxInput } = {}
	for _, child in folder():GetChildren() do
		if child:IsA("BasePart") then
			local label = child:GetAttribute("Label")
			table.insert(boxes, {
				id = child.Name,
				label = if typeof(label) == "string" then label else child.Name,
				landmark = child:GetAttribute("Landmark") == true,
				position = child.Position,
				size = child.Size,
			})
		end
	end
	return boxes
end

local function export(): boolean
	local rows = ZoneExport.rows(readBoxes())
	local problems = ZoneExport.check(rows)
	if #problems > 0 then
		warn("[YardZone] Not exported. Fix these first:\n  " .. table.concat(problems, "\n  "))
		return false
	end
	local text = ZoneExport.toJson(rows)
	-- recorded warns why (Studio busy, or the write errored); the text in
	-- ServerStorage is then stale, so this must not report success.
	local wrote = recorded("Export yard zones", function()
		local value = ServerStorage:FindFirstChild("YardZonesExport")
		if value == nil or not value:IsA("StringValue") then
			if value ~= nil then
				value:Destroy()
			end
			value = Instance.new("StringValue")
			value.Name = "YardZonesExport"
			value.Parent = ServerStorage
		end
		(value :: StringValue).Value = text
	end)
	if not wrote then
		warn("[YardZone] Not exported: ServerStorage.YardZonesExport was not updated")
		return false
	end
	print("[YardZone] " .. tostring(#rows) .. " zones passed the validator. Paste into zones.json:\n" .. text)
	return true
end

local toolbar = plugin:CreateToolbar("Beacon Yard")
local loadButton = toolbar:CreateButton("Load zones", "Show zones.json as boxes in Workspace.YardZones", "")
local addButton = toolbar:CreateButton("Add zone", "Add a zone box where the camera looks", "")
local exportButton = toolbar:CreateButton("Export zones", "Validate the boxes and write zones.json text", "")
for _, button in { loadButton, addButton, exportButton } do
	button.ClickableWhenViewportHidden = true
end

loadButton.Click:Connect(load)
addButton.Click:Connect(add)
exportButton.Click:Connect(export)
