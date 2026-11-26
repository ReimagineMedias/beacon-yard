--!strict

-- Starts from m14-ship.
-- Learner file. The pure rules of a service loader that replaces the
-- hand-ordered start calls in src/server/init.server.luau.
--   order(specs, roots): specs lists every service and the names it
--   depends on. Return the names so that each service comes after all of
--   its deps. When several services are ready at the same time, take the
--   one whose name sorts first, then look again, so the result never
--   depends on the order of specs. With roots, return only the roots and
--   everything they need, directly or through other services.
--   On a problem return nil and a message instead:
--     "unknown dependency: <service> needs <dep>" for a dep no spec names;
--     "cycle: A -> B -> A" for a loop, naming only the services in the loop.
--   boot(specs, modules, roots): call order. On an error return false and
--   the message without calling anything. Otherwise call init() on every
--   module in order (skip a module with no init), then start(deps) on every
--   module in order, where deps holds exactly the modules that service
--   declared, by name. Return true.
-- Do not edit architecture-at-scale.luau.

export type ServiceSpec = {
	name: string,
	deps: { string },
}

export type Module = {
	init: (() -> ())?,
	start: ((deps: { [string]: Module }) -> ())?,
}

local Loader = {}

function Loader.order(specs: { ServiceSpec }, roots: { string }?): ({ string }?, string?)
	local names = {}
	for _, spec in specs do
		table.insert(names, spec.name)
	end
	return names, nil
end

function Loader.boot(specs: { ServiceSpec }, modules: { [string]: Module }, roots: { string }?): (boolean, string?)
	return false, "not written yet"
end

return Loader
