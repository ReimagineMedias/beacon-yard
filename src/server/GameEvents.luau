--!strict

-- One place where gameplay moments are announced (m16): a coin picked up,
-- a drill survived, a crawler or the drone knocked out, a purchase, an
-- upgrade, a beacon repair. The quest board listens here, so CoinService
-- does not need to know quests exist, and a new listener (an achievement,
-- an analytics funnel) never touches the services that fire.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Signal"))

export type Event = "coin" | "drill_survived" | "crawler_down" | "drone_down" | "purchase" | "repair" | "upgrade"

local GameEvents = {}

GameEvents.fired = Signal.new() :: Signal.Signal<Player, Event, number>

function GameEvents.fire(player: Player, event: Event, amount: number?)
	GameEvents.fired:Fire(player, event, amount or 1)
end

return GameEvents
