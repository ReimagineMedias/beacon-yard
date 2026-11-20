--!strict

-- Starts from m09-react-shop.
-- Level 3 check for React props and re-rendering. Run it from either
-- command bar:
--   require(game.ReplicatedStorage.GameTests.challenges["react-title"]).run(nil)
-- It mounts the Title in work/react_title.luau into a detached Folder,
-- reads the label, renders again with more coins, and reads it again.
-- React renders on the next frame, so each read waits for the change.
-- Not part of the default suite.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NAME = "react_title"

local function labelText(container: Instance): string?
	local label = container:FindFirstChildWhichIsA("TextLabel")
	if label ~= nil then
		return label.Text
	end
	return nil
end

local function waitForText(container: Instance, wanted: string): boolean
	local deadline = os.clock() + 2
	while os.clock() < deadline do
		if labelText(container) == wanted then
			return true
		end
		task.wait(0.05)
	end
	return labelText(container) == wanted
end

local function run(ctx: { expect: ((name: string, ok: boolean, reason: string) -> ())? }?)
	local function expect(name: string, ok: boolean, reason: string)
		if type(ctx) == "table" and ctx.expect then
			ctx.expect(name, ok, reason)
		elseif ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end

	local packages = ReplicatedStorage:WaitForChild("Packages")
	local React = require(packages:WaitForChild("React"))
	local ReactRoblox = require(packages:WaitForChild("ReactRoblox"))
	local challenges = script.Parent
	if challenges == nil then
		expect(NAME, false, "react-title is not parented")
		return
	end
	local Title = require(challenges:WaitForChild("work"):WaitForChild("react_title"))

	local container = Instance.new("Folder")
	local root = ReactRoblox.createRoot(container)

	root:render(React.createElement(Title, { coins = 5 }))
	local poor = waitForText(container, "Quartermaster")
	root:render(React.createElement(Title, { coins = 150 }))
	local rich = waitForText(container, "Rich!")
	root:render(React.createElement(Title, { coins = 99 }))
	local back = waitForText(container, "Quartermaster")
	root:unmount()

	if poor and rich and back then
		expect(NAME, true, "")
	else
		expect(
			NAME,
			false,
			string.format(
				"5 coins -> %s, 150 coins -> %s, 99 coins -> %s",
				tostring(poor),
				tostring(rich),
				tostring(back)
			)
		)
	end
end

return {
	name = "react-title",
	milestone = "m09-react-shop",
	run = run,
}
