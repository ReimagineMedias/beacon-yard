--!strict

-- Text in the player's language. Roblox keeps a player's language as a
-- Translator: an object that turns a key from a LocalizationTable into
-- text for that locale and fills in the {placeholders}. The table is
-- src/locale/Strings.csv, which Rojo turns into
-- LocalizationService.BeaconStrings.
--
-- Getting a Translator takes a moment and can fail, so load() runs once
-- in the background and every call to t() works before, and without, it:
-- until a Translator arrives, or when it has no entry, the English text
-- from ShopLabels is used. The English text is also what a developer sees
-- in Studio, whatever the Studio locale is.

local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShopLabels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ShopLabels"))

local Localize = {}

local translator: Translator? = nil

-- Loads the player's Translator. Yields, so call it from its own thread.
-- A failure leaves English in place.
function Localize.load()
	local player = Players.LocalPlayer
	if player == nil then
		return
	end
	local ok, result = pcall(function()
		return LocalizationService:GetTranslatorForPlayerAsync(player)
	end)
	if ok then
		translator = result :: Translator
	end
end

-- True once a Translator has loaded. A test can read this; the shop does
-- not need to.
function Localize.ready(): boolean
	return translator ~= nil
end

-- A Translator writes a number argument with two decimals (5 becomes
-- "5.00"), so every value goes in as text and the number keeps its own
-- tostring.
local function asText(args: ShopLabels.Args?): ShopLabels.Args?
	if args == nil then
		return nil
	end
	local text: ShopLabels.Args = {}
	for name, value in args do
		text[name] = tostring(value)
	end
	return text
end

-- The text for a key, with its {placeholders} filled from args. A
-- Translator throws when it has no entry for the key, so the call is in
-- pcall and the English text takes over.
function Localize.t(key: string, args: ShopLabels.Args?): string
	local current = translator
	if current ~= nil then
		local ok, text = pcall(function()
			return current:FormatByKey(key, asText(args))
		end)
		if ok and typeof(text) == "string" then
			return text
		end
	end
	return ShopLabels.english(key, args)
end

return Localize
