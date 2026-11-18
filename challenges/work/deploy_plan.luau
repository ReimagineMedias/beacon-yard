--!strict

-- Starts from m06-drone-wrench.
-- Learner file. Deploy: the three decisions a CI deploy job makes.
-- targetFor maps a Git ref to the place it deploys to: "refs/heads/main" is
-- "staging", a release tag of the form "refs/tags/v1.4.0" (three numbers) is
-- "production", and everything else (pull request merges, other branches,
-- milestone tags such as "refs/tags/m06-drone-wrench", "refs/tags/v1.4") is
-- "none".
-- readOperation reads a decoded Open Cloud operation from the place
-- publishing API: not done is "pending"; done with an error is "failed" and
-- carries the error message; done with no response is "failed" with a
-- message; done with a response whose isPublished is not true is
-- "unpublished" (the upload was saved but players do not see it) with the
-- revision; done and published is "published" with the revision.
-- testVerdict reads a finished Luau execution task and its log messages.
-- A task whose state is QUEUED or PROCESSING is "running". CANCELLED and
-- FAILED are "fail". COMPLETE is "pass" only when no line starts with
-- "TEST FAIL", at least one line starts with "TEST PASS", and a line starts
-- with "TEST SUITE DONE"; otherwise it is "fail". Each log message is one
-- print and may hold several lines. Count lines that start with TEST PASS,
-- TEST FAIL and TEST SKIP. A skip never fails a run.
-- Do not edit deploy.luau.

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
	if string.find(ref, "main", 1, true) then
		return "production"
	end
	return "staging"
end

function DeployPlan.readOperation(op: Operation): Publish
	if op.done then
		return { state = "published" }
	end
	return { state = "pending" }
end

function DeployPlan.testVerdict(task: Task): Verdict
	local verdict = if task.state == "COMPLETE" then "pass" else "fail"
	return { verdict = verdict, passed = 0, failed = 0, skipped = 0 }
end

return DeployPlan
