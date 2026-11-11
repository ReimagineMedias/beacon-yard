# React, level 3: props and re-rendering

Starts from `m09-react-shop`.

Edit `challenges/work/react_title.luau`. Leave `challenges/react-title.luau` alone. Run the check from either command bar:

```lua
require(game.ReplicatedStorage.GameTests.challenges["react-title"]).run(nil)
```

A component is a function. React calls it with the props the parent gave, takes the Instances it describes, and calls it again whenever the props or state change. Your job is to let the props decide the text:

```lua
local function Title(props: TitleProps)
	return React.createElement("TextLabel", {
		Text = if props.coins >= 100 then "Rich!" else "Quartermaster",
	})
end
```

Nothing in the function creates a TextLabel or sets its `Text` later. The test renders three times (5, 150 and 99 coins) into the same root. React keeps the one TextLabel it made the first time and writes only the property that changed, so the label ends up with its first text again rather than a second label appearing.

Two things to look for when it fails:

1. `5 coins -> false`: the component is not returning a TextLabel at all, or the packages are missing. Run `wally install` and rebuild the place file.
2. `150 coins -> false`: the text did not change. A common slip is reading `coins` once at the top of the file instead of from `props` inside the function.

Rendering is asynchronous. `root:render` schedules the work for the next frame, which is why the test polls for up to two seconds.

In the shop, `ShopApp` does the same thing at a larger scale: `coins` is state that a hook updates from the leaderstats value, and every label that shows it is re-described when it changes.
