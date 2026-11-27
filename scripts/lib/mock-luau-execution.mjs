// Test preload for run-luau-tests.mjs: a scripted Open Cloud Luau execution
// API, so no test touches the network. MOCK_LUAU is JSON:
// { create: { status, body }, polls: [{ status, body }], logs: { body } }.
// The last poll repeats if the script asks for more. Poll delays are instant.

const scenario = JSON.parse(process.env.MOCK_LUAU ?? "{}");
const polls = [...(scenario.polls ?? [])];

function reply(step) {
	const body = typeof step.body === "string" ? step.body : JSON.stringify(step.body);
	return new Response(body, { status: step.status ?? 200 });
}

globalThis.fetch = async (url, init = {}) => {
	if (init.method === "POST") {
		return reply(scenario.create);
	}
	if (String(url).endsWith("/logs")) {
		return reply(scenario.logs);
	}
	return reply(polls.length > 1 ? polls.shift() : polls[0]);
};

const realSetTimeout = globalThis.setTimeout;
globalThis.setTimeout = (callback, ms, ...rest) => realSetTimeout(callback, ms >= 1000 ? 0 : ms, ...rest);
