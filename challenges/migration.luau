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

local function run(ctx: { expect: ((name: string, ok: boolean, reason: string) -> ())? }?)
	local function expect(name: string, ok: boolean, reason: string)
		if type(ctx) == "table" and ctx.expect then
			ctx.expect(name, ok, reason)
		elseif ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end

	local server = ServerScriptService:FindFirstChild("Server")
	local moduleScript = server and server:FindFirstChild("DataMigration")
	if moduleScript == nil or not moduleScript:IsA("ModuleScript") then
		expect(NAME, false, "ServerScriptService.Server.DataMigration is missing")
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
		expect(NAME, true, "")
	else
		expect(
			NAME,
			false,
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
