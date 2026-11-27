--!strict

-- How each named model streams to clients. Workspace.StreamingEnabled
-- (from m14) sends parts near the player and drops far ones. A model's
-- ModelStreamingMode changes that for the model:
--
--   Persistent  always sent, from the moment the player joins. For a
--               landmark: first-time players steer by the beacon, so it
--               must be visible from anywhere.
--   Atomic      sent all at once or not at all. For an enemy: a crawler
--               that arrives without its Humanoid is worse than none.
--   Default     the engine decides, part by part.
--
-- Everything not listed keeps Default. Keep Persistent rare: every
-- persistent model costs memory on every client, near or far.

local StreamingPlan = {}

StreamingPlan.MODES = { "Default", "Atomic", "Persistent", "PersistentPerPlayer", "Nonatomic" }

StreamingPlan.PLAN = {
	Beacon = "Persistent",
	Crawler = "Atomic",
	PhysicsExhibit = "Atomic",
} :: { [string]: string }

-- The mode name for a model name; "Default" when it is not in the plan.
function StreamingPlan.modeFor(modelName: string): string
	return StreamingPlan.PLAN[modelName] or "Default"
end

-- Problems in the plan: a mode that is not a ModelStreamingMode name.
function StreamingPlan.problems(): { string }
	local problems = {}
	for name, mode in StreamingPlan.PLAN do
		if table.find(StreamingPlan.MODES, mode) == nil then
			table.insert(problems, name .. ": " .. mode .. " is not a ModelStreamingMode")
		end
	end
	table.sort(problems)
	return problems
end

-- Sets model.ModelStreamingMode from the plan.
function StreamingPlan.apply(model: Model)
	local mode = StreamingPlan.modeFor(model.Name)
	for _, item in Enum.ModelStreamingMode:GetEnumItems() do
		if item.Name == mode then
			model.ModelStreamingMode = item
			return
		end
	end
end

return StreamingPlan
