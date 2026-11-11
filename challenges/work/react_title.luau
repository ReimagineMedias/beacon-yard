--!strict

-- Starts from m09-react-shop.
-- Learner file for the react-title challenge. A component is a function
-- from props to a description of Instances. Title should show
-- "Quartermaster", and "Rich!" once the player has 100 coins or more.
-- Right now it ignores its props, so it never changes.
-- challenges/react-title.luau mounts it and checks the text.
-- Do not edit react-title.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("React"))

export type TitleProps = {
	coins: number,
}

local function Title(_props: TitleProps)
	return React.createElement("TextLabel", {
		Text = "Quartermaster",
	})
end

return Title
