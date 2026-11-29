--!strict

-- Season dates parse to Unix seconds and back, and the season file has no
-- overlapping beats.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local SeasonPlan = require(ReplicatedStorage.Shared.SeasonPlan)
local LiveOpsCalendar = require(ReplicatedStorage.Shared.LiveOpsCalendar)
local Content = require(ReplicatedStorage.Shared.Content)
local ContentSchema = require(ReplicatedStorage.Shared.ContentSchema)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local function row(id: string, starts: string, ends: string): SeasonPlan.BeatRow
	return { id = id, label = id, kind = "scrap_rush", starts = starts, ends = ends, multiplier = 2, enabled = true }
end

describe("SeasonPlan.parseUtc", function()
	it("reads the epoch and a leap day", function()
		expect(SeasonPlan.parseUtc("1970-01-01T00:00Z")).toBe(0)
		local leapDay = SeasonPlan.parseUtc("2000-02-29T00:00Z") :: number
		expect(SeasonPlan.parseUtc("2000-03-01T00:00Z")).toBe(leapDay + 86400)
	end)

	it("refuses impossible dates and other formats", function()
		expect(SeasonPlan.parseUtc("2026-02-29T00:00Z")).toBeNil()
		expect(SeasonPlan.parseUtc("2026-13-01T00:00Z")).toBeNil()
		expect(SeasonPlan.parseUtc("2026-12-04 18:00")).toBeNil()
		expect(SeasonPlan.parseUtc("2026-12-04T24:00Z")).toBeNil()
	end)

	it("round-trips through formatUtc", function()
		for _, text in { "2026-12-04T18:00Z", "2027-02-28T23:59Z", "2028-02-29T12:30Z" } do
			expect(SeasonPlan.formatUtc(SeasonPlan.parseUtc(text) :: number)).toBe(text)
		end
	end)
end)

describe("SeasonPlan.problems", function()
	it("accepts the shipped season", function()
		expect(SeasonPlan.problems(Content.files().season)).toEqual({})
	end)

	it("finds overlapping enabled beats, and ignores a disabled one", function()
		local rows = {
			row("a", "2026-12-04T00:00Z", "2026-12-06T00:00Z"),
			row("b", "2026-12-05T00:00Z", "2026-12-07T00:00Z"),
		}
		expect(SeasonPlan.problems(rows)).toEqual({ "season: a and b overlap" })
		rows[2].enabled = false
		expect(SeasonPlan.problems(rows)).toEqual({})
	end)

	it("lets back-to-back beats touch, like LiveOpsCalendar", function()
		local rows = {
			row("a", "2026-12-04T00:00Z", "2026-12-06T00:00Z"),
			row("b", "2026-12-06T00:00Z", "2026-12-08T00:00Z"),
		}
		expect(SeasonPlan.problems(rows)).toEqual({})
		local beats: { LiveOpsCalendar.EventBeat } = {}
		for _, beat in SeasonPlan.beats(rows) do
			table.insert(
				beats,
				{ id = beat.id, enabled = beat.enabled, startsAt = beat.startsAt, endsAt = beat.endsAt }
			)
		end
		expect(LiveOpsCalendar.hasOverlap(beats)).toBe(false)
	end)

	it("finds a beat that ends before it starts", function()
		expect(SeasonPlan.problems({ row("x", "2026-12-06T00:00Z", "2026-12-04T00:00Z") })).toContain(
			"season[1]: x ends before it starts"
		)
	end)
end)

local function experiment(id: string, starts: string, ends: string): SeasonPlan.ExperimentRow
	return { id = id, flag = "ftue_beam_hint", starts = starts, ends = ends }
end

-- A 20-day season (one beat each end) with a clean window in the middle.
local function season(): { SeasonPlan.BeatRow }
	return {
		row("a", "2026-12-01T00:00Z", "2026-12-03T00:00Z"),
		row("b", "2026-12-19T00:00Z", "2026-12-21T00:00Z"),
	}
end

describe("SeasonPlan.problems with experiments", function()
	it("accepts the shipped season and experiments", function()
		local files = Content.files()
		expect(SeasonPlan.problems(files.season, files.experiments)).toEqual({})
	end)

	it("keeps the one-argument answer when no experiments are given", function()
		expect(SeasonPlan.problems({ row("a", "2026-12-01T00:00Z", "2026-12-03T00:00Z") })).toEqual({})
	end)

	it("accepts an experiment of 14 days and one of 60", function()
		expect(SeasonPlan.problems(season(), { experiment("x", "2026-12-04T00:00Z", "2026-12-18T00:00Z") })).toEqual({})
		local long =
			{ row("a", "2026-12-01T00:00Z", "2026-12-03T00:00Z"), row("b", "2027-03-01T00:00Z", "2027-03-02T00:00Z") }
		expect(SeasonPlan.problems(long, { experiment("x", "2026-12-04T00:00Z", "2027-02-02T00:00Z") })).toEqual({})
	end)

	it("reports an experiment shorter than 14 days", function()
		local problems = SeasonPlan.problems(season(), { experiment("x", "2026-12-04T00:00Z", "2026-12-17T00:00Z") })
		expect(problems).toEqual({ "experiments[1]: x runs 13 days, but an experiment needs at least 14" })
	end)

	it("reports an experiment longer than 60 days", function()
		local long =
			{ row("a", "2026-12-01T00:00Z", "2026-12-03T00:00Z"), row("b", "2027-03-01T00:00Z", "2027-03-02T00:00Z") }
		local problems = SeasonPlan.problems(long, { experiment("x", "2026-12-04T00:00Z", "2027-02-03T00:00Z") })
		expect(problems).toEqual({ "experiments[1]: x runs 61 days, but an experiment takes at most 60" })
	end)

	it("reports bad dates and an experiment that ends before it starts", function()
		local problems = SeasonPlan.experimentProblems({
			experiment("x", "soon", "2026-12-17T00:00Z"),
			experiment("y", "2026-12-17T00:00Z", "2026-12-04T00:00Z"),
		})
		expect(problems).toContain("experiments[1].starts: not a UTC time like 2026-11-19T00:00Z")
		expect(problems).toContain("experiments[2]: y ends before it starts")
	end)

	it("reports an enabled beat inside an experiment, and ignores a disabled one", function()
		local rows = season()
		table.insert(rows, row("mid", "2026-12-08T00:00Z", "2026-12-09T00:00Z"))
		local experiments = { experiment("x", "2026-12-04T00:00Z", "2026-12-18T00:00Z") }
		expect(SeasonPlan.problems(rows, experiments)).toEqual({ "experiment x overlaps beat mid" })
		rows[3].enabled = false
		expect(SeasonPlan.problems(rows, experiments)).toEqual({})
	end)

	it("lets a beat touch the edge of an experiment", function()
		local rows = {
			row("a", "2026-12-01T00:00Z", "2026-12-04T00:00Z"),
			row("b", "2026-12-18T00:00Z", "2026-12-21T00:00Z"),
		}
		expect(SeasonPlan.problems(rows, { experiment("x", "2026-12-04T00:00Z", "2026-12-18T00:00Z") })).toEqual({})
	end)

	it("reports a season whose beats span less than 14 days", function()
		local rows = {
			row("a", "2026-12-01T00:00Z", "2026-12-03T00:00Z"),
			row("b", "2026-12-10T00:00Z", "2026-12-12T00:00Z"),
		}
		local problems = SeasonPlan.problems(rows, {})
		expect(problems).toEqual({ "season s01: its beats span 11 days, but a season needs at least 14" })
	end)

	it("checks each season on its own", function()
		local s1 = row("a", "2026-12-01T00:00Z", "2026-12-16T00:00Z")
		local short = row("b", "2027-03-01T00:00Z", "2027-03-10T00:00Z")
		short.season = "s02"
		local problems = SeasonPlan.problems({ s1, short }, {})
		expect(problems).toEqual({ "season s02: its beats span 9 days, but a season needs at least 14" })
		short.ends = "2027-03-15T00:00Z"
		expect(SeasonPlan.problems({ s1, short }, {})).toEqual({})
	end)

	it("counts a row with no season field as s01", function()
		local plain = row("a", "2026-12-01T00:00Z", "2026-12-03T00:00Z")
		local tagged = row("b", "2026-12-10T00:00Z", "2026-12-17T00:00Z")
		tagged.season = "s01"
		expect(SeasonPlan.problems({ plain, tagged }, {})).toEqual({})
		expect(SeasonPlan.beats({ plain })[1].season).toBe("s01")
	end)

	it("still keeps beats of different seasons out of an experiment window", function()
		local s1 = row("a", "2026-12-01T00:00Z", "2026-12-16T00:00Z")
		local s2 = row("b", "2027-03-01T00:00Z", "2027-03-20T00:00Z")
		s2.season = "s02"
		local problems = SeasonPlan.problems({ s1, s2 }, { experiment("x", "2027-03-05T00:00Z", "2027-03-19T00:00Z") })
		expect(problems).toEqual({ "experiment x overlaps beat b" })
	end)
end)

describe("SeasonPlan.seasonIds and beatsFor", function()
	it("lists the season ids sorted, and picks one season's rows", function()
		local a = row("a", "2026-12-01T00:00Z", "2026-12-02T00:00Z")
		local b = row("b", "2027-03-01T00:00Z", "2027-03-02T00:00Z")
		local c = row("c", "2027-03-05T00:00Z", "2027-03-06T00:00Z")
		b.season, c.season = "s02", "s02"
		local rows = { b, a, c }
		expect(SeasonPlan.seasonIds(rows)).toEqual({ "s01", "s02" })
		expect(SeasonPlan.beatsFor(rows, "s02")).toEqual({ b, c })
		expect(SeasonPlan.beatsFor(rows, "s01")).toEqual({ a })
		expect(SeasonPlan.beatsFor(rows, "s09")).toEqual({})
		expect(SeasonPlan.seasonIds(SeasonPlan.beats(rows))).toEqual({ "s01", "s02" })
	end)
end)

describe("ContentSchema.validateAll with experiments", function()
	it("fails the data check when a beat sits inside an experiment", function()
		local files: { [string]: unknown } = {
			season = {
				{
					id = "a",
					label = "A",
					kind = "scrap_rush",
					starts = "2026-12-01T00:00Z",
					ends = "2026-12-03T00:00Z",
					multiplier = 2,
					enabled = true,
				},
				{
					id = "mid",
					label = "Mid",
					kind = "scrap_rush",
					starts = "2026-12-08T00:00Z",
					ends = "2026-12-09T00:00Z",
					multiplier = 2,
					enabled = true,
				},
				{
					id = "b",
					label = "B",
					kind = "scrap_rush",
					starts = "2026-12-19T00:00Z",
					ends = "2026-12-21T00:00Z",
					multiplier = 2,
					enabled = true,
				},
			},
			experiments = {
				{ id = "x", flag = "ftue_beam_hint", starts = "2026-12-04T00:00Z", ends = "2026-12-18T00:00Z" },
			},
		}
		local problems = {}
		for _, problem in ContentSchema.validateAll(files) do
			if string.find(problem, "overlaps", 1, true) then
				table.insert(problems, problem)
			end
		end
		expect(problems).toEqual({ "experiment x overlaps beat mid" })
	end)
end)

describe("SeasonPlan.tiersReached", function()
	it("counts the tiers an XP total has reached", function()
		local thresholds = { 100, 250, 500 }
		expect(SeasonPlan.tiersReached(thresholds, 0)).toBe(0)
		expect(SeasonPlan.tiersReached(thresholds, 100)).toBe(1)
		expect(SeasonPlan.tiersReached(thresholds, 499)).toBe(2)
		expect(SeasonPlan.tiersReached(thresholds, 9999)).toBe(3)
	end)
end)

describe("SeasonPlan.upcoming", function()
	it("lists the next beats, soonest first", function()
		local beats = SeasonPlan.beats(Content.files().season)
		local now = SeasonPlan.parseUtc("2026-12-01T00:00Z") :: number
		local soon = SeasonPlan.upcoming(beats, now, 2)
		expect(#soon).toBe(2)
		expect(soon[1].id).toBe("rush-1")
		expect(soon[2].id).toBe("repair-week-1")
	end)
end)
