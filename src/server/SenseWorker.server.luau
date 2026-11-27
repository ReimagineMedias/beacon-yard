--!strict

-- The crawlers' eyes, run in parallel. CrawlerService makes eight Actors
-- and clones this Script under each. The copy under an Actor binds the
-- "Sense" message in the parallel phase: it is sent a batch of crawlers,
-- the players' snapshot and the shared `targets` table, and writes the
-- nearest living player's id for each crawler (0 for nobody). It only
-- reads its own copies of the data, so it needs no locks. The tie rule in
-- FrameBudget.sense (lower id wins) makes the answer the same whatever
-- order an Actor sees the players in.
--
-- The original Script, outside any Actor, does nothing. It is the
-- template CrawlerService clones.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FrameBudget = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FrameBudget"))

local actor = script:GetActor()
if actor == nil then
	return
end

actor:BindToMessageParallel(
	"Sense",
	function(crawlers: { FrameBudget.Crawler }, players: { FrameBudget.Player }, targets: SharedTable)
		debug.profilebegin("CrawlerSense")
		for _, crawler in crawlers do
			local target = FrameBudget.sense(crawler.position, players)
			targets[crawler.id] = target or 0 -- 0 means nobody
		end
		debug.profileend()
	end
)

-- The scheduler sends only to Actors that are bound, so it sets this last.
actor:SetAttribute("Ready", true)
