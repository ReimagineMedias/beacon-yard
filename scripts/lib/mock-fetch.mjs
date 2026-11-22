// Test preload for publish-place.mjs: replaces fetch with a scripted Open Cloud
// and makes the two second poll delay instant, so no test touches the network.
// MOCK_PUBLISH is JSON: { upload: { status, body }, polls: [{ status, body }] }.
// A body that is a string is sent as is, anything else is JSON encoded. The
// last poll repeats if the script asks for more.

const scenario = JSON.parse(process.env.MOCK_PUBLISH ?? "{}");
const polls = [...(scenario.polls ?? [])];

function reply(step) {
	const body = typeof step.body === "string" ? step.body : JSON.stringify(step.body);
	return new Response(body, { status: step.status ?? 200 });
}

globalThis.fetch = async (url, init = {}) => {
	if (init.method === "PATCH") {
		return reply(scenario.upload);
	}
	return reply(polls.length > 1 ? polls.shift() : polls[0]);
};

const realSetTimeout = globalThis.setTimeout;
globalThis.setTimeout = (callback, ms, ...rest) => realSetTimeout(callback, ms >= 1000 ? 0 : ms, ...rest);
