# Writing a plugin, Level 3

Starts from `m06-drone-wrench`.

The Yard Ruler from the level 2 challenge prints the distance between two selected parts. Level 3 makes it leave a mark: a Part named `RulerMark` halfway between them, with the distance stored as an attribute.

1. Insert two parts, name them `RulerA` and `RulerB`, and move them at least 4 studs apart.
2. Put this in a Script under ServerStorage, select it, and choose **Save as Local Plugin** from the Plugins tab. Delete the Script from ServerStorage afterwards and edit the copy under PluginDebugService.

```lua
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local Selection = game:GetService("Selection")

local toolbar = plugin:CreateToolbar("Beacon Yard")
local button = toolbar:CreateButton("Yard Ruler", "Distance between two selected parts", "")
button.ClickableWhenViewportHidden = true

button.Click:Connect(function()
	local selected = Selection:Get()
	local a, b = selected[1], selected[2]
	if not (a and b and a:IsA("BasePart") and b:IsA("BasePart")) then
		warn("[Yard Ruler] Select two parts first")
		return
	end

	local distance = (b.Position - a.Position).Magnitude
	print(string.format("[Yard Ruler] %s to %s: %.2f studs", a.Name, b.Name, distance))

	local recording = ChangeHistoryService:TryBeginRecording("Yard Ruler mark")
	if not recording then
		return
	end

	local old = workspace:FindFirstChild("RulerMark")
	if old then
		old:Destroy()
	end
	local mark = Instance.new("Part")
	mark.Name = "RulerMark"
	mark.Anchored = true
	mark.CanCollide = false
	mark.Size = Vector3.new(1, 1, 1)
	mark.Position = a.Position:Lerp(b.Position, 0.5)
	mark:SetAttribute("RulerDistance", distance)
	mark.Parent = workspace

	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end)
```

3. Select `RulerA`, then `RulerB`, and press **Yard Ruler** on the Plugins tab.
4. From the command bar:

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges["studio-plugins"])
challenge.run(nil)
```

Passing lines: `TEST PASS plugin_ruler_parts`, `plugin_ruler_midpoint`, `plugin_ruler_distance`, `plugin_ruler_flags`.

Why the recording: without `ChangeHistoryService`, Ctrl+Z cannot undo what the plugin did. Why `Anchored` before `Parent`: an unanchored part parented into Workspace can start to fall as soon as physics runs. `a.Position:Lerp(b.Position, 0.5)` is the midpoint from the 3D math lesson.

Move `RulerB` and press the button again. The old mark is replaced, and the test still passes, because it measures the parts where they are now.
