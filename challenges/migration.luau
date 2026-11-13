--!strict

-- Starts from m10-memory.
-- Level 2 for the ProfileStore chapter: a messier legacy record.
-- DataMigration is pure, so a second copy from the command bar's require
-- cache is fine. Run on the server command bar:
--   require(game.ReplicatedStorage.GameTests.challenges.migration).run(nil)
-- An early bug saved some coins as text, such as "85". readLegacy must
-- turn a numeric string into a number, and anything else still into 0.
-- Not part of the default suite.

local ServerScriptService = game:GetService("ServerScriptService")

local NAME = "migration_string_coins"

type Legacy = { coins: number, speedOwned: boolean }

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
end

local function run(_ctx: unknown)
	local server = ServerScriptService:FindFirstChild("Server")
	local moduleScript = server and server:FindFirstChild("DataMigration")
	if moduleScript == nil or not moduleScript:IsA("ModuleScript") then
		fail(NAME, "ServerScriptService.Server.DataMigration is missing")
		return
	end
	local DataMigration = require(moduleScript) :: { readLegacy: (raw: unknown) -> Legacy? }

	local function coins(raw: unknown): number
		local record = DataMigration.readLegacy(raw)
		return if record then record.coins else -1
	end

	local text = coins({ coins = "85" })
	local textFraction = coins({ coins = "85.9" })
	local number = coins({ coins = 40 })
	local word = coins({ coins = "lots" })
	local negativeText = coins({ coins = "-3" })
	if text == 85 and textFraction == 85 and number == 40 and word == 0 and negativeText == 0 then
		pass(NAME)
	else
		fail(
			NAME,
			string.format(
				"text=%d textFraction=%d number=%d word=%d negativeText=%d",
				text,
				textFraction,
				number,
				word,
				negativeText
			)
		)
	end
end

return {
	name = "migration",
	milestone = "m10-memory",
	run = run,
}
