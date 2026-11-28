--!strict

-- The custom fields of an Analytics event, as a plain function. Roblox
-- honours only the keys CustomField01 to CustomField03, with string
-- values, and keeps at most 8,000 distinct combinations per experience.
-- So a field holds a small fixed set of words (an outcome, a quest id,
-- "Wave 3"), never a user id or a timestamp. Analytics.customFields
-- calls this; it has no services in it, so a spec can run it.

local AnalyticsFields = {}

-- Up to three strings: the first goes to CustomField01, the second to
-- CustomField02, the third to CustomField03. Empty strings are dropped
-- first, so the rest move up, and strings past the third are ignored.
-- Returns nil when nothing is left to send.
function AnalyticsFields.build(fields: { string }?): { [string]: string }?
	if fields == nil then
		return nil
	end
	local keys = {
		Enum.AnalyticsCustomFieldKeys.CustomField01.Name,
		Enum.AnalyticsCustomFieldKeys.CustomField02.Name,
		Enum.AnalyticsCustomFieldKeys.CustomField03.Name,
	}
	local out: { [string]: string } = {}
	local used = 0
	for _, field in fields do
		if used >= #keys then
			break
		end
		if field ~= "" then
			used += 1
			out[keys[used]] = field
		end
	end
	if used == 0 then
		return nil
	end
	return out
end

return AnalyticsFields
