--!strict

-- The season calendar's dates and beats (m17). data/season.json
-- lists the beats of a twelve-week season: a Scrap Rush weekend, a repair
-- week, each with UTC start and end times written as "2026-12-04T18:00Z".
-- Text dates keep the file readable (and away from ten-digit numbers);
-- this module turns them into Unix seconds and into the EventBeat rows
-- LiveOpsCalendar checks. Pure: no requires and no Roblox calls, so
-- ContentSchema, the specs and the Lune commands can use it.
--
-- data/experiments.json lists the per-player experiments (rows of id,
-- flag, starts, ends). An experiment needs a clean window: no enabled beat
-- inside it, because an event changes who plays and how fast, so the lift
-- you measure only describes an event week. Roblox in-game experiments
-- also run 14 to 60 days, and a season shorter than 14 days cannot hold
-- one, so those limits are checked here too.
--
-- A season row may carry a `season` id such as "s02". A row without one
-- belongs to "s01", so Season 1's rows stay as they are. Every season is
-- checked on its own: its enabled beats must span MIN_SEASON_DAYS.

export type BeatRow = {
	id: string,
	label: string,
	kind: string,
	starts: string,
	ends: string,
	multiplier: number,
	enabled: boolean,
	-- The season this beat belongs to; missing means DEFAULT_SEASON.
	season: string?,
}

export type ExperimentRow = {
	id: string,
	flag: string,
	starts: string,
	ends: string,
}

export type Beat = {
	id: string,
	season: string,
	label: string,
	kind: string,
	enabled: boolean,
	startsAt: number,
	endsAt: number,
	multiplier: number,
}

local SeasonPlan = {}

-- Roblox in-game experiments run 14 to 60 days (Config re-exports these).
SeasonPlan.MIN_EXPERIMENT_DAYS = 14
SeasonPlan.MAX_EXPERIMENT_DAYS = 60
-- A season holds at least one experiment, so it is at least this long.
SeasonPlan.MIN_SEASON_DAYS = 14
-- The season a row belongs to when it has no `season` field.
SeasonPlan.DEFAULT_SEASON = "s01"

local DAY = 86400

-- Days from 1970-01-01 to a civil date (Howard Hinnant's algorithm).
local function daysFromCivil(year: number, month: number, day: number): number
	local y = if month <= 2 then year - 1 else year
	local era = math.floor(y / 400)
	local yoe = y - era * 400
	local mp = (month + 9) % 12
	local doy = math.floor((153 * mp + 2) / 5) + day - 1
	local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
	return era * 146097 + doe - 719468
end

local function daysInMonth(year: number, month: number): number
	if month == 2 then
		local leap = (year % 4 == 0 and year % 100 ~= 0) or year % 400 == 0
		return if leap then 29 else 28
	end
	return if month == 4 or month == 6 or month == 9 or month == 11 then 30 else 31
end

-- Unix seconds for "YYYY-MM-DDTHH:MMZ" (UTC), or nil when it is not a
-- real date and time in that form.
function SeasonPlan.parseUtc(text: string): number?
	local year, month, day, hour, minute = string.match(text, "^(%d%d%d%d)%-(%d%d)%-(%d%d)T(%d%d):(%d%d)Z$")
	if year == nil then
		return nil
	end
	local y, mo, d, h, mi =
		tonumber(year) :: number,
		tonumber(month) :: number,
		tonumber(day) :: number,
		tonumber(hour) :: number,
		tonumber(minute) :: number
	if mo < 1 or mo > 12 or d < 1 or d > daysInMonth(y, mo) or h > 23 or mi > 59 then
		return nil
	end
	return daysFromCivil(y, mo, d) * 86400 + h * 3600 + mi * 60
end

-- "YYYY-MM-DDTHH:MMZ" for Unix seconds, the inverse of parseUtc.
function SeasonPlan.formatUtc(seconds: number): string
	local days = math.floor(seconds / 86400)
	local rest = seconds - days * 86400
	-- civil from days (Hinnant)
	local z = days + 719468
	local era = math.floor(z / 146097)
	local doe = z - era * 146097
	local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
	local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
	local mp = math.floor((5 * doy + 2) / 153)
	local day = doy - math.floor((153 * mp + 2) / 5) + 1
	local month = if mp < 10 then mp + 3 else mp - 9
	local year = yoe + era * 400 + (if month <= 2 then 1 else 0)
	return string.format(
		"%04d-%02d-%02dT%02d:%02dZ",
		year,
		month,
		day,
		math.floor(rest / 3600),
		math.floor(rest % 3600 / 60)
	)
end

local function seasonOf(row: { season: string? }): string
	return row.season or SeasonPlan.DEFAULT_SEASON
end

-- The season ids the rows use, sorted. Rows or Beats both work.
function SeasonPlan.seasonIds<R>(beats: { R }): { string }
	local rows = (beats :: unknown) :: { { season: string? } }
	local seen: { [string]: boolean } = {}
	local ids: { string } = {}
	for _, row in rows do
		local id = seasonOf(row)
		if not seen[id] then
			seen[id] = true
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end

-- The rows (or Beats) of one season, in their order, enabled or not.
function SeasonPlan.beatsFor<R>(beats: { R }, seasonId: string): { R }
	local rows = (beats :: unknown) :: { { season: string? } }
	local found = {}
	for _, row in rows do
		if seasonOf(row) == seasonId then
			table.insert(found, row)
		end
	end
	return (found :: unknown) :: { R }
end

-- Beats with Unix times, in file order. A row with a bad date is left out;
-- ContentSchema reports it, so a valid file loses nothing here.
function SeasonPlan.beats<R>(input: { R }): { Beat }
	-- Generic, so the generated SeasonBeatRow (with its narrower kind)
	-- can be passed straight in.
	local rows = (input :: unknown) :: { BeatRow }
	local beats: { Beat } = {}
	for _, row in rows do
		local startsAt = SeasonPlan.parseUtc(row.starts)
		local endsAt = SeasonPlan.parseUtc(row.ends)
		if startsAt ~= nil and endsAt ~= nil then
			table.insert(beats, {
				id = row.id,
				season = seasonOf(row),
				label = row.label,
				kind = row.kind,
				enabled = row.enabled,
				startsAt = startsAt,
				endsAt = endsAt,
				multiplier = row.multiplier,
			})
		end
	end
	return beats
end

-- Problems an experiments file has on its own: dates that do not parse, an
-- experiment that ends before it starts, and one shorter than
-- MIN_EXPERIMENT_DAYS or longer than MAX_EXPERIMENT_DAYS.
function SeasonPlan.experimentProblems<R>(input: { R }): { string }
	local rows = (input :: unknown) :: { ExperimentRow }
	local problems = {}
	for index, row in rows do
		local startsAt = SeasonPlan.parseUtc(row.starts)
		local endsAt = SeasonPlan.parseUtc(row.ends)
		if startsAt == nil then
			table.insert(
				problems,
				string.format("experiments[%d].starts: not a UTC time like 2026-11-19T00:00Z", index)
			)
		end
		if endsAt == nil then
			table.insert(problems, string.format("experiments[%d].ends: not a UTC time like 2026-12-04T00:00Z", index))
		end
		if startsAt ~= nil and endsAt ~= nil then
			local days = (endsAt - startsAt) / DAY
			if endsAt <= startsAt then
				table.insert(problems, string.format("experiments[%d]: %s ends before it starts", index, row.id))
			elseif days < SeasonPlan.MIN_EXPERIMENT_DAYS then
				table.insert(
					problems,
					string.format(
						"experiments[%d]: %s runs %g days, but an experiment needs at least %d",
						index,
						row.id,
						days,
						SeasonPlan.MIN_EXPERIMENT_DAYS
					)
				)
			elseif days > SeasonPlan.MAX_EXPERIMENT_DAYS then
				table.insert(
					problems,
					string.format(
						"experiments[%d]: %s runs %g days, but an experiment takes at most %d",
						index,
						row.id,
						days,
						SeasonPlan.MAX_EXPERIMENT_DAYS
					)
				)
			end
		end
	end
	return problems
end

-- Problems between the two files: an enabled beat that overlaps an
-- experiment window (touching is fine, in any season), and a season whose
-- enabled beats span less than MIN_SEASON_DAYS (each season on its own). Rows with bad dates are left out here;
-- the per-file checks report them.
function SeasonPlan.crossProblems<B, E>(beatRows: { B }, experimentRows: { E }): { string }
	local problems = {}
	local beats = SeasonPlan.beats(beatRows)
	local experiments = (experimentRows :: unknown) :: { ExperimentRow }
	for _, experiment in experiments do
		local startsAt = SeasonPlan.parseUtc(experiment.starts)
		local endsAt = SeasonPlan.parseUtc(experiment.ends)
		if startsAt ~= nil and endsAt ~= nil then
			for _, beat in beats do
				if beat.enabled and beat.startsAt < endsAt and startsAt < beat.endsAt then
					table.insert(problems, string.format("experiment %s overlaps beat %s", experiment.id, beat.id))
				end
			end
		end
	end
	for _, seasonId in SeasonPlan.seasonIds(beats) do
		local first: number? = nil
		local last: number? = nil
		for _, beat in SeasonPlan.beatsFor(beats, seasonId) do
			if beat.enabled then
				first = math.min(first or beat.startsAt, beat.startsAt)
				last = math.max(last or beat.endsAt, beat.endsAt)
			end
		end
		if first ~= nil and last ~= nil and (last - first) / DAY < SeasonPlan.MIN_SEASON_DAYS then
			table.insert(
				problems,
				string.format(
					"season %s: its beats span %g days, but a season needs at least %d",
					seasonId,
					(last - first) / DAY,
					SeasonPlan.MIN_SEASON_DAYS
				)
			)
		end
	end
	return problems
end

-- Problems a season file has beyond single-row rules: dates that do not
-- parse, a beat that ends before it starts, and enabled beats that overlap
-- (two events at once double-pay and confuse players). With `experiments`
-- it also reports experimentProblems and crossProblems. Without it the
-- answer is the one-file answer, as before.
function SeasonPlan.problems<B, E>(input: { B }, experiments: { E }?): { string }
	local rows = (input :: unknown) :: { BeatRow }
	local problems = {}
	for index, row in rows do
		local startsAt = SeasonPlan.parseUtc(row.starts)
		local endsAt = SeasonPlan.parseUtc(row.ends)
		if startsAt == nil then
			table.insert(problems, string.format("season[%d].starts: not a UTC time like 2026-12-04T18:00Z", index))
		end
		if endsAt == nil then
			table.insert(problems, string.format("season[%d].ends: not a UTC time like 2026-12-06T18:00Z", index))
		end
		if startsAt ~= nil and endsAt ~= nil and endsAt <= startsAt then
			table.insert(problems, string.format("season[%d]: %s ends before it starts", index, row.id))
		end
	end
	local beats = SeasonPlan.beats(rows)
	for i = 1, #beats do
		for j = i + 1, #beats do
			local a, b = beats[i], beats[j]
			if a.enabled and b.enabled and a.startsAt < b.endsAt and b.startsAt < a.endsAt then
				table.insert(problems, string.format("season: %s and %s overlap", a.id, b.id))
			end
		end
	end
	if experiments ~= nil then
		for _, problem in SeasonPlan.experimentProblems(experiments) do
			table.insert(problems, problem)
		end
		for _, problem in SeasonPlan.crossProblems(rows, experiments) do
			table.insert(problems, problem)
		end
	end
	return problems
end

-- How many tiers `xp` has reached, given each tier's XP in order.
function SeasonPlan.tiersReached(thresholds: { number }, xp: number): number
	local reached = 0
	for index, need in thresholds do
		if xp >= need then
			reached = index
		else
			break
		end
	end
	return reached
end

-- The next enabled beats that start after now, soonest first.
function SeasonPlan.upcoming(beats: { Beat }, now: number, count: number): { Beat }
	local later: { Beat } = {}
	for _, beat in beats do
		if beat.enabled and beat.startsAt > now then
			table.insert(later, beat)
		end
	end
	table.sort(later, function(a: Beat, b: Beat): boolean
		return a.startsAt < b.startsAt
	end)
	return table.move(later, 1, math.min(count, #later), 1, {})
end

return SeasonPlan
