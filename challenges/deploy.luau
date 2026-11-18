--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for deploys: the three decisions a CI deploy job makes about
-- a ref, a publish operation and a finished Luau execution task. It reads
-- only work/deploy_plan.luau and calls no network. The ids, revisions and
-- task logs below are made up.
-- Not part of the default suite.

type Publish = {
	state: string,
	revision: string?,
	message: string?,
}

type Verdict = {
	verdict: string,
	passed: number,
	failed: number,
	skipped: number,
}

type Operation = {
	done: boolean?,
	error: { code: number?, message: string? }?,
	response: { revisionId: string?, isPublished: boolean? }?,
}

type Task = {
	state: string,
	logs: { string },
}

local DeployPlan = require(script.Parent:WaitForChild("work"):WaitForChild("deploy_plan")) :: {
	targetFor: (ref: string) -> string,
	readOperation: (op: Operation) -> Publish,
	testVerdict: (task: Task) -> Verdict,
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local function expect(ctx: ChallengeCtx?, name: string, ok: boolean, reason: string)
	if ctx ~= nil and ctx.expect ~= nil then
		ctx.expect(name, ok, reason)
		return
	end
	if ok then
		print("TEST PASS " .. name)
	else
		print("TEST FAIL " .. name .. ": " .. reason)
	end
end

local function target(ref: string): string
	local ok, result = pcall(DeployPlan.targetFor, ref)
	if ok then
		return result
	end
	return "error"
end

local function publish(op: Operation): Publish?
	local ok, result = pcall(DeployPlan.readOperation, op)
	if ok then
		return result
	end
	return nil
end

local function verdict(task: Task): Verdict?
	local ok, result = pcall(DeployPlan.testVerdict, task)
	if ok then
		return result
	end
	return nil
end

local function run(ctx: ChallengeCtx?)
	expect(
		ctx,
		"deploy_main_is_staging",
		target("refs/heads/main") == "staging",
		"a push to main deploys to staging, got " .. target("refs/heads/main")
	)

	expect(
		ctx,
		"deploy_release_tag_is_production",
		target("refs/tags/v1.4.0") == "production",
		"a three-number v tag deploys to production, got " .. target("refs/tags/v1.4.0")
	)

	local others = {
		"refs/pull/12/merge",
		"refs/heads/fix/loop",
		"refs/tags/m06-drone-wrench",
		"refs/tags/v1.4",
		"refs/tags/v1.4.0-rc1",
	}
	local leaked = {}
	for _, ref in others do
		if target(ref) ~= "none" then
			table.insert(leaked, ref)
		end
	end
	expect(
		ctx,
		"deploy_everything_else_is_none",
		#leaked == 0,
		"these refs must not deploy anywhere: " .. table.concat(leaked, ", ")
	)

	local pending = publish({ done = false })
	local empty = publish({ done = true })
	expect(
		ctx,
		"publish_pending_and_empty",
		pending ~= nil
			and pending.state == "pending"
			and empty ~= nil
			and empty.state == "failed"
			and empty.message ~= nil,
		"not done is pending; done with no response and no error is failed, with a message"
	)

	local failed = publish({ done = true, error = { code = 3, message = "place file rejected" } })
	expect(
		ctx,
		"publish_failed",
		failed ~= nil and failed.state == "failed" and failed.message == "place file rejected",
		"done with an error is failed and keeps the error message"
	)

	local saved = publish({ done = true, response = { revisionId = "41", isPublished = false } })
	expect(
		ctx,
		"publish_unpublished",
		saved ~= nil and saved.state == "unpublished" and saved.revision == "41",
		"published = false saves a version players never see: state unpublished, revision 41"
	)

	local live = publish({ done = true, response = { revisionId = "42", isPublished = true } })
	expect(
		ctx,
		"publish_published",
		live ~= nil and live.state == "published" and live.revision == "42",
		"done and isPublished true is published, revision 42"
	)

	local good = verdict({
		state = "COMPLETE",
		logs = {
			"TEST PASS pad_pays\nTEST PASS shop_speed",
			"TEST SKIP datastore_roundtrip: no access",
			"TEST SUITE DONE",
		},
	})
	expect(
		ctx,
		"verdict_pass_counts",
		good ~= nil and good.verdict == "pass" and good.passed == 2 and good.failed == 0 and good.skipped == 1,
		"two passes and a skip, then the done line, is a pass with those counts"
	)

	local bad = verdict({
		state = "COMPLETE",
		logs = { "TEST PASS a", "TEST FAIL b: wrong", "TEST SUITE DONE" },
	})
	expect(
		ctx,
		"verdict_fail_line",
		bad ~= nil and bad.verdict == "fail" and bad.passed == 1 and bad.failed == 1,
		"one TEST FAIL line fails the run even though the task COMPLETEd"
	)

	local silent = verdict({ state = "COMPLETE", logs = {} })
	local cut = verdict({ state = "COMPLETE", logs = { "TEST PASS a" } })
	expect(
		ctx,
		"verdict_silence_is_not_a_pass",
		silent ~= nil and silent.verdict == "fail" and cut ~= nil and cut.verdict == "fail",
		"no logs, or no TEST SUITE DONE line, means the tests did not finish: fail"
	)

	local running = verdict({ state = "PROCESSING", logs = {} })
	local queued = verdict({ state = "QUEUED", logs = {} })
	local crashed = verdict({ state = "FAILED", logs = { "TEST PASS a", "TEST SUITE DONE" } })
	local stopped = verdict({ state = "CANCELLED", logs = {} })
	expect(
		ctx,
		"verdict_states",
		running ~= nil
			and running.verdict == "running"
			and queued ~= nil
			and queued.verdict == "running"
			and crashed ~= nil
			and crashed.verdict == "fail"
			and stopped ~= nil
			and stopped.verdict == "fail",
		"QUEUED and PROCESSING are running; FAILED and CANCELLED are fail whatever the logs say"
	)

	print("TEST SUITE DONE")
end

return {
	name = "deploy",
	milestone = "m06-drone-wrench",
	run = run,
}
