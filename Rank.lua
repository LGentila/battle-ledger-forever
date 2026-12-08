-- Battle Ledger Forever: rank, weekly cap, weeks and seasons.
--
-- The PvP rank is the renown of the major faction 2800, as in Blizzard's own
-- PvP tab. The season total is the total of the current rank plus the points
-- earned in it. The weekly cap is a rank: the season total cannot go past the
-- total of that rank before the next weekly reset, and points earned beyond
-- it are lost.

local _, ns = ...

local R = {}
ns.Rank = R

R.lastState = nil -- last state read this session, shown while values are hidden
R.lastTotal = nil -- last season total read this session

local WEEK = 7 * 86400

-- Total season points that a rank stands for, read in the game; the built-in
-- table is only used if the game does not answer.
function R.TotalForRank(rank)
    rank = ns.Number(rank)
    if not rank then
        return nil
    end
    if rank <= 0 then
        return 0
    end
    local total = C_MajorFactions and ns.Number(ns.SafeCall(C_MajorFactions.GetTotalReputationForRenownLevel,
        ns.RANK_FACTION_ID, rank))
    if total then
        R.tableSource = "game"
        return total
    end
    R.tableSource = "builtin"
    return ns.D.TotalForRank(rank)
end

-- Reads the rank, the points toward the next rank, the season total and this
-- week's cap. Returns nil if the game doesn't give them yet, and nil, true
-- if they are hidden for now (secret values).
function R.Read()
    if not C_MajorFactions then
        return nil
    end
    local info = ns.SafeCall(C_MajorFactions.GetMajorFactionProgressionInfo, ns.RANK_FACTION_ID)
    if ns.IsSecret(info) then
        return nil, true
    end
    if type(info) ~= "table" then
        return nil
    end
    local rank, earned, threshold = info.renownLevel, info.renownReputationEarned, info.renownLevelThreshold
    if ns.IsSecret(rank) or ns.IsSecret(earned) or ns.IsSecret(threshold) then
        return nil, true
    end
    rank, earned, threshold = ns.Number(rank), ns.Number(earned), ns.Number(threshold)
    if not (rank and earned and threshold) then
        return nil
    end

    local s = { rank = rank, earned = earned, threshold = threshold, time = time() }
    s.maxRank = ns.PositiveNumber(info.maxLevel)
    s.week = ns.PositiveNumber(info.weekNumber)
    s.isMax = s.maxRank ~= nil and rank >= s.maxRank
    if not s.isMax and threshold > 0 then
        s.remaining = math.max(threshold - earned, 0)
    end

    local base = R.TotalForRank(rank)
    if base then
        s.total = base + earned
        R.lastTotal = s.total
    end

    -- The weekly cap is a rank: the season total can't go past the points
    -- that rank needs until the next weekly reset.
    s.capRank = ns.PositiveNumber(info.currentWeekProgressiveMaxLevel)
    if s.capRank then
        s.capTotal = ns.PositiveNumber(R.TotalForRank(s.capRank))
        if s.capTotal and s.total then
            s.weekLeft = math.max(s.capTotal - s.total, 0)
            s.capped = s.weekLeft <= 0
        else
            s.capped = rank >= s.capRank
        end
    end
    s.season = ns.CurrentSeason()
    s.weekKey = ns.WeekKey()
    return s
end

-- A state rebuilt from the values saved for a character.
local function FromSaved(saved)
    if type(saved) ~= "table" or not saved.rank then
        return nil
    end
    local s = {}
    for k, v in pairs(saved) do
        s[k] = v
    end
    s.isMax = s.maxRank ~= nil and s.rank >= s.maxRank
    if not s.isMax and (s.threshold or 0) > 0 and s.earned then
        s.remaining = math.max(s.threshold - s.earned, 0)
    end
    if s.capTotal and s.total then
        s.weekLeft = math.max(s.capTotal - s.total, 0)
        s.capped = s.weekLeft <= 0
    end
    s.stale = true
    return s
end
R.FromSaved = FromSaved

-- The state to show: read now, or the last one known (marked "stale") when
-- the game hides the values. The second value is true when they are hidden.
function R.GetState()
    local s, hidden = R.Read()
    if s then
        R.lastState = s
        return s, false
    end
    if R.lastState then
        return R.lastState, hidden
    end
    local entry = ns.Char()
    return entry and FromSaved(entry.rank), hidden
end

-- Saves the state in the character's record, for the Characters tab.
function R.Save(s)
    local entry = ns.Char()
    if not (entry and s) then
        return
    end
    entry.rank = {
        rank = s.rank, earned = s.earned, threshold = s.threshold, total = s.total,
        capRank = s.capRank, capTotal = s.capTotal, maxRank = s.maxRank, week = s.week,
        weekKey = s.weekKey, season = s.season, time = s.time or time(),
    }
end

-- Reads the rank, saves it and tells the windows. Retried after combat when
-- the values are hidden.
function R.Update()
    local s, hidden = R.Read()
    if not s then
        R.hidden = hidden
        return nil
    end
    R.hidden = false
    local previous = R.lastState
    R.lastState = s
    R.Save(s)
    if not previous or previous.total ~= s.total or previous.rank ~= s.rank or previous.capRank ~= s.capRank then
        ns.Fire("RANK_CHANGED", s, previous)
    end
    return s
end

---------------------------------------------------------------------------
-- Weeks
---------------------------------------------------------------------------
-- Keeps, for each week, the weekly cap and the Call to Arms, with the raw
-- signals they were found from, the cap of the previous week, and the dates
-- of the Call to Arms read in the calendar (do they cover the whole week or
-- only the weekend?).
function R.RecordWeek()
    local db = ns.db
    local key = db and ns.WeekKey()
    if not key then
        return
    end
    local s = R.Read()
    local _, all = ns.BG.List()
    local holiday, source = ns.BG.GetHoliday(all)
    local week = db.weeks[key]
    if type(week) ~= "table" then
        week = { firstSeen = time() }
        db.weeks[key] = week
    end
    week.lastSeen = time()
    week.season = ns.CurrentSeason() or week.season
    if s then
        week.seasonWeek = s.week or week.seasonWeek
        week.capRank = s.capRank or week.capRank
        week.capTotal = s.capTotal or week.capTotal
    end
    if not week.prevCapRank then
        local prev = db.weeks[key - WEEK]
        if type(prev) == "table" and prev.capRank then
            week.prevCapRank, week.prevCapTotal = prev.capRank, prev.capTotal
        end
    end
    if holiday then
        week.cta = ns.AddToSet(week.cta, holiday.name)
        week.ctaSource = ns.AddToSet(week.ctaSource, source)
        local found = ns.BG.calendarHoliday
        if source == "calendar" and found then
            week.ctaStart = found.start or week.ctaStart
            week.ctaEnd = found.finish or week.ctaEnd
        end
    end
    week.gameFlags = ns.AddToSet(week.gameFlags, ns.BG.GameFlags(all))
    local titles = ns.BG.calendarTitles
    if titles then
        for title in (titles .. ";"):gmatch("(.-);") do
            week.calendar = ns.AddToSet(week.calendar, title)
        end
    end
end

-- Weeks, most recent first: { key, data }.
function R.Weeks()
    local list = {}
    for key, week in pairs(ns.db and ns.db.weeks or {}) do
        if type(key) == "number" and type(week) == "table" then
            table.insert(list, { key = key, data = week })
        end
    end
    table.sort(list, function(a, b)
        return a.key > b.key
    end)
    return list
end

-- Cap total of the current week, from the game or from the week's record:
-- the same for every character (to be checked in the game).
function R.CurrentCapTotal()
    local s = R.GetState()
    if s and s.capTotal and not s.stale then
        return s.capTotal, s.capRank
    end
    local key = ns.WeekKey()
    local week = key and ns.db and ns.db.weeks[key]
    if type(week) == "table" and week.capTotal then
        return week.capTotal, week.capRank
    end
    return nil
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
ns.RegisterEvent("UPDATE_FACTION", function()
    -- Very frequent: grouped.
    ns.Debounce("rank", 0.3, R.Update)
end)

ns.RegisterEvent("MAJOR_FACTION_RENOWN_LEVEL_CHANGED", function()
    ns.Debounce("rank", 0.3, R.Update)
end)

ns.Listen("LOGIN", function()
    R.Update()
end)

ns.Listen("COMBAT_ENDED", function()
    if R.hidden then
        R.Update()
    end
end)
