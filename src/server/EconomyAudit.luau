--!strict

-- An audit trail for large coin grants. Most coins arrive five at a time
-- from the pads; a grant of Config.AUDIT_GRANT_THRESHOLD coins or more (a
-- Coin Pack, a weekly quest, a refund by the live team) is rare enough to
-- record one by one. Each record keeps who, how much, the balance after,
-- what paid it (the sku) and when, in a short in-memory log the incident
-- runbook reads first, and as an economy_audit custom event so the
-- Creator Hub keeps it after the server closes. A run of large grants
-- from one sku is the first sign of a pricing bug or an exploit.
--
-- Analytics.coinSource calls record for every source, so no service needs
-- to remember to.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

export type Entry = { at: number, userId: number, amount: number, balance: number, sku: string }

local EconomyAudit = {}

local LIMIT = 200
local entries: { Entry } = {}

-- True when a grant of `amount` is large enough to audit.
function EconomyAudit.isHighValue(amount: number): boolean
	return amount >= Config.AUDIT_GRANT_THRESHOLD
end

-- Records a grant when it is large enough. Returns true when recorded.
-- `log` sends the custom event; Analytics passes its own logger so this
-- module needs no require back to it.
function EconomyAudit.record(
	player: Player,
	amount: number,
	balance: number,
	sku: string,
	log: ((player: Player, name: string, value: number) -> ())?
): boolean
	if not EconomyAudit.isHighValue(amount) then
		return false
	end
	table.insert(entries, { at = os.time(), userId = player.UserId, amount = amount, balance = balance, sku = sku })
	if #entries > LIMIT then
		table.remove(entries, 1)
	end
	print(string.format("[Audit] %d coins to %d from %s, balance %d", amount, player.UserId, sku, balance))
	if log ~= nil then
		log(player, "economy_audit_" .. sku, amount)
	end
	return true
end

-- The recent large grants, oldest first.
function EconomyAudit.recent(): { Entry }
	return table.clone(entries)
end

return EconomyAudit
