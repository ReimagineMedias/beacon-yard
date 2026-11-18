# Deploy, level 3: the decisions a CI deploy job makes

Starts from `m06-drone-wrench`.

The check is `challenges/deploy.luau`. It is not part of the default suite. You edit `challenges/work/deploy_plan.luau`. It needs no API key and no network: it checks the three decisions a deploy job makes, which are the easiest to get wrong and the cheapest to test. The ids, revisions and logs in the test are made up.

```lua
require(game.ReplicatedStorage.GameTests.challenges.deploy).run(nil)
```

- `deploy_main_is_staging`, `deploy_release_tag_is_production`, `deploy_everything_else_is_none`: only `refs/heads/main` and a tag of three numbers (`refs/tags/v1.4.0`) deploy. Pull request merges, other branches, milestone tags, `v1.4` and `v1.4.0-rc1` do nothing.
- `publish_pending_and_empty`, `publish_failed`, `publish_unpublished`, `publish_published`: the place publishing API answers with an operation. Not done is pending. An `error` is a failure with its message. A finished upload with `isPublished` not true was saved but is not live, which is what happens when the request forgets `"published": true`.
- `verdict_pass_counts`, `verdict_fail_line`, `verdict_silence_is_not_a_pass`, `verdict_states`: a Luau execution task that COMPLETEs only means the script ran to the end. Read the logs. A pass needs at least one `TEST PASS`, no `TEST FAIL` and the `TEST SUITE DONE` line. Silence is a fail. Each log message is one `print` and may hold several lines.

The stock file sends main to production, every other ref to staging, treats any finished operation as published, and passes any COMPLETE task. Every check fails on it.

## Sketch

`work/deploy_plan.luau`

```lua
export type Publish = {
	state: string,
	revision: string?,
	message: string?,
}

export type Verdict = {
	verdict: string,
	passed: number,
	failed: number,
	skipped: number,
}

export type Operation = {
	done: boolean?,
	error: { code: number?, message: string? }?,
	response: { revisionId: string?, isPublished: boolean? }?,
}

export type Task = {
	state: string,
	logs: { string },
}

local DeployPlan = {}

function DeployPlan.targetFor(ref: string): string
	if ref == "refs/heads/main" then
		return "staging"
	end
	if string.match(ref, "^refs/tags/v%d+%.%d+%.%d+$") then
		return "production"
	end
	return "none"
end

function DeployPlan.readOperation(op: Operation): Publish
	if op.done ~= true then
		return { state = "pending" }
	end
	local err = op.error
	if err ~= nil then
		return { state = "failed", message = err.message or "unknown error" }
	end
	local response = op.response
	if response == nil then
		return { state = "failed", message = "the operation finished with no response" }
	end
	if response.isPublished ~= true then
		return { state = "unpublished", revision = response.revisionId }
	end
	return { state = "published", revision = response.revisionId }
end

function DeployPlan.testVerdict(task: Task): Verdict
	local passed, failed, skipped, finished = 0, 0, 0, false
	for _, message in task.logs do
		for line in string.gmatch(message, "[^\n]+") do
			if string.sub(line, 1, 9) == "TEST PASS" then
				passed += 1
			elseif string.sub(line, 1, 9) == "TEST FAIL" then
				failed += 1
			elseif string.sub(line, 1, 9) == "TEST SKIP" then
				skipped += 1
			elseif string.sub(line, 1, 15) == "TEST SUITE DONE" then
				finished = true
			end
		end
	end
	local verdict = "fail"
	if task.state == "QUEUED" or task.state == "PROCESSING" then
		verdict = "running"
	elseif task.state == "COMPLETE" and failed == 0 and passed > 0 and finished then
		verdict = "pass"
	end
	return { verdict = verdict, passed = passed, failed = failed, skipped = skipped }
end

return DeployPlan
```

In the CI job, the same functions sit around the real requests: `targetFor(github.ref)` picks the place id, `readOperation` is called on each poll of `GET /assets/v1/operations/{id}`, and `testVerdict` reads the task and its log messages after the polling ends.
