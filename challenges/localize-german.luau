--!strict

-- Starts from m14-ship.
-- Level 2 for the localisation chapter: add a language.
-- Run it from either command bar during Play:
--   require(game.ReplicatedStorage.GameTests.challenges["localize-german"]).run(nil)
-- Add a German column, de, to src/locale/Strings.csv. Every key needs a
-- German text, and every {placeholder} in the English must appear in it,
-- because FormatByKey throws when an argument has nowhere to go. Rebuild
-- the place file after you edit the CSV. Not part of the default suite.

local LocalizationService = game:GetService("LocalizationService")

local NAME = "localize_german"

local function placeholders(text: string): { string }
	local found: { string } = {}
	for name in string.gmatch(text, "{(%w+)}") do
		table.insert(found, name)
	end
	return found
end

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

	local strings = LocalizationService:FindFirstChild("BeaconStrings")
	if strings == nil or not strings:IsA("LocalizationTable") then
		expect(NAME, false, "LocalizationService.BeaconStrings is missing. Rebuild the place file")
		return
	end
	local entries = strings:GetEntries() :: { { Key: string, Source: string, Values: { [string]: string } } }
	local problems: { string } = {}
	for _, entry in entries do
		local german = entry.Values.de
		if typeof(german) ~= "string" or german == "" then
			table.insert(problems, entry.Key .. " has no German text")
		else
			for _, name in placeholders(entry.Source) do
				if string.find(german, "{" .. name .. "}", 1, true) == nil then
					table.insert(problems, entry.Key .. " lost {" .. name .. "}")
				end
			end
		end
	end
	if #problems > 0 then
		expect(NAME, false, table.concat(problems, "; "))
		return
	end
	local german = strings:GetTranslator("de")
	local ok, text = pcall(function()
		return german:FormatByKey("shop.price", { n = 5 })
	end)
	if ok and string.find(text, "5", 1, true) ~= nil then
		expect(NAME, true, "")
	else
		expect(NAME, false, "the German Translator could not format shop.price: " .. tostring(text))
	end
end

return {
	name = "localize-german",
	milestone = "m14-ship",
	run = run,
}
