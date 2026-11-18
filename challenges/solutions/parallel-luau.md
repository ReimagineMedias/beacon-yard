# Parallel Luau challenge solution

Starts from `m06-drone-wrench`.

Show this after you have tried. Edit only `challenges/parallel_luau_work.luau`.

`phaseFor` should allow the parallel phase only for operations the docs call safe, and treat everything else as serial. An API with no thread safety level is Unsafe by default. `splitIntoBatches` lost the remainder: 10 jobs on 4 actors became 2, 2, 2, 2.

```lua
local PARALLEL_OK = {
	Raycast = true, -- WorldRoot:Raycast, Thread Safety: Safe
	["math.noise"] = true, -- plain Luau math
}

function Work.phaseFor(operation: string): "parallel" | "serial"
	if PARALLEL_OK[operation] then
		return "parallel"
	end
	return "serial"
end

function Work.splitIntoBatches(count: number, actors: number): { number }
	local batches: { number } = {}
	local each = math.floor(count / actors)
	local extra = count - each * actors
	for i = 1, actors do
		table.insert(batches, if i <= extra then each + 1 else each)
	end
	return batches
end
```

`ComputeAsync` (Path) is Thread Safety: Unsafe, `WriteVoxels` must run in the serial phase, and `require` cannot run in a desynchronized phase, so all three are serial.

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges["parallel-luau"])
challenge.run(nil)
```

Passes: `raycast_parallel`, `noise_parallel`, `path_serial`, `voxels_serial`, `require_serial`, `unknown_serial`, `split_even`, `split_remainder`, `split_few`.
