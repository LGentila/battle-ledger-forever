-- Battle Ledger Forever: CSV export.
--
-- Every match, finished queue and week as CSV text, in a window where the
-- whole text is already selected (Ctrl+C), like /rpf export with the new
-- fields. Characters are numbered by default (a stable number per
-- character, never its name); a box of the window adds the names.

local _, ns = ...
local L = ns.L

local E = {}
ns.Export = E

local WEEK = 7 * 86400

local function CsvField(value)
    if value == nil then
        return ""
    elseif type(value) == "boolean" then
        return value and "1" or "0"
    elseif ns.IsSecret(value) then
        return ""
    end
    value = tostring(value)
    if value:find('[,"\r\n]') then
        value = '"' .. value:gsub('"', '""') .. '"'
    end
    return value
end
E.CsvField = CsvField

-- Takes the fields as arguments: a table with missing values (nil) would
-- have an unreliable length.
local function CsvLine(...)
    local cells = {}
    for i = 1, select("#", ...) do
        cells[i] = CsvField((select(i, ...)))
    end
    return table.concat(cells, ",")
end
E.CsvLine = CsvLine

-- Times are numbers; the dates read in the calendar are already texts.
local function DateText(t)
    if type(t) == "string" then
        return t
    elseif type(t) ~= "number" then
        return nil
    end
    return date("%Y-%m-%d %H:%M:%S", t)
end

local function WeekStart(key)
    if type(key) ~= "number" then
        return nil
    end
    return date("%Y-%m-%d", key - WEEK)
end

local function InstanceId(key)
    return type(key) == "string" and key:match("^%d+$") and tonumber(key) or nil
end

-- The character column: its number, or its name when asked.
local function Character(key, names)
    if key == nil then
        return nil
    end
    if names then
        return ns.CharacterName(key)
    end
    return ns.CharacterNumber(key)
end

local MATCH_COLUMNS = table.concat({
    "end_time", "start_time", "game_day", "week_start", "season", "season_week", "character", "level", "faction",
    "battleground", "instance_id", "result", "call_to_arms", "cta_battleground", "cta_source", "game_holiday_flags",
    "gain", "gain_in_match", "gain_at_scoreboard", "credit_delay_s", "total_before", "total_after", "rank_before",
    "rank_after", "cap_rank", "cap_total", "capped", "season_reset", "duration_s", "time_in_bg_s", "stay_s",
    "gates_s", "queue_s", "queue_source", "queue_estimate_s", "queues_open", "group", "honorable_kills",
    "hk_scoreboard", "killing_blows", "deaths", "honor", "damage", "healing", "imported", "game_build",
    "addon_version",
}, ",")

local function MatchLine(m, names)
    return CsvLine(
        DateText(m.time), DateText(m.start), m.day, WeekStart(m.week), m.season, m.seasonWeek,
        Character(m.char, names), m.level, m.faction, ns.BG.Name(m.key), InstanceId(m.key), m.result,
        m.cta and true or false, m.ctaBG, m.ctaSource, m.flags, m.gain, m.gainInMatch, m.gainAtEnd,
        m.creditDelay, m.before, m.after, m.rankBefore, m.rankAfter, m.capRank, m.capTotal,
        m.capped and true or false, m.seasonReset and true or nil, m.duration, m.inBG, m.stay, m.gates,
        m.queueTime, m.queueSrc, m.queueEst, m.queues, m.group and true or nil, m.hk, m.hkScore, m.kb,
        m.deaths, m.honor, m.damage, m.healing, m.imported, m.build, m.version)
end

-- Rank points of each battleground, result and Call to Arms, from the
-- matches that are measures (since /blf forget).
local function Summary()
    local db = ns.db
    local from = db.measuresFrom or 0
    local groups, list = {}, {}
    for _, m in ipairs(db.matches) do
        if (m.time or 0) >= from and ns.Stats.IsLearnable(m) then
            local id = m.key .. "|" .. m.result .. "|" .. (m.cta and "1" or "0")
            local g = groups[id]
            if not g then
                g = { key = m.key, name = ns.BG.Name(m.key), result = m.result, cta = m.cta and true or false,
                    gains = {} }
                groups[id] = g
                list[#list + 1] = g
            end
            table.insert(g.gains, m.gain)
        end
    end
    table.sort(list, function(a, b)
        if a.name ~= b.name then
            return a.name < b.name
        elseif a.result ~= b.result then
            return a.result > b.result -- win first
        end
        return not a.cta and b.cta
    end)
    return list
end

-- The whole text. names: include the characters' names. Returns the text
-- and the numbers of matches and weeks.
function E.Build(names)
    local db = ns.db
    local lines = {}
    local function add(line)
        lines[#lines + 1] = line
    end
    add(("# %s %s, data export"):format(ns.TITLE, ns.AddonVersion()))
    add(("# exported %s, game %s, client %s"):format(date("%Y-%m-%d %H:%M"), ns.GameBuild() or "?", ns.Locale()))
    add(names and "# characters: names" or "# characters: numbers (the same number for the same character)")
    add("# gain: rank points of the match (season total after leaving minus season total when entering)")
    add("")

    add("[summary]")
    add("battleground,instance_id,result,call_to_arms,matches,median,min,max")
    for _, g in ipairs(Summary()) do
        local sorted = ns.SortedCopy(g.gains)
        add(CsvLine(g.name, InstanceId(g.key), g.result, g.cta, #sorted, ns.Median(sorted), sorted[1],
            sorted[#sorted]))
    end
    add("")

    add("[matches]")
    add(MATCH_COLUMNS)
    for _, m in ipairs(db.matches) do
        add(MatchLine(m, names))
    end
    add("")

    add("[queues]")
    add("end_time,character,battleground,instance_id,faction,outcome,queue_s,queue_source,estimate_s,"
        .. "queues_open,group,season,call_to_arms")
    for _, q in ipairs(db.queues) do
        add(CsvLine(DateText(q.ended), Character(q.char, names), q.key and ns.BG.Name(q.key), InstanceId(q.key),
            q.faction, q.outcome, q.tag and math.floor(q.tag + 0.5), q.src, q.est and math.floor(q.est + 0.5),
            q.count, q.group and true or nil, q.season, q.cta and true or false))
    end
    add("")

    add("[weeks]")
    add("week_start,season,season_week,cap_rank,cap_total,prev_cap_rank,prev_cap_total,call_to_arms,cta_source,"
        .. "cta_start,cta_end,game_holiday_flags,calendar_holidays,first_seen,last_seen")
    local keys = {}
    for key in pairs(db.weeks) do
        if type(key) == "number" then
            keys[#keys + 1] = key
        end
    end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local w = db.weeks[key]
        add(CsvLine(WeekStart(key), w.season, w.seasonWeek, w.capRank, w.capTotal, w.prevCapRank, w.prevCapTotal,
            w.cta, w.ctaSource, DateText(w.ctaStart), DateText(w.ctaEnd), w.gameFlags, w.calendar,
            DateText(w.firstSeen), DateText(w.lastSeen)))
    end
    add("")

    add("[ranks]")
    add("rank,total_points")
    local state = ns.Rank.GetState()
    for rank = 1, (state and state.maxRank) or 14 do
        local total = ns.Rank.TotalForRank(rank)
        if total then
            add(CsvLine(rank, total))
        end
    end
    return table.concat(lines, "\n"), #db.matches, #keys
end

-- The export window (built on first use).
function E.Show()
    local window = E.window
    if not window then
        window = ns.UI.TextWindow({
            name = "BattleLedgerForeverExport",
            title = L.EXPORT_TITLE,
            hint = L.EXPORT_HINT,
            readOnly = true,
            check = { label = L.EXPORT_NAMES, tip = L.EXPORT_NAMES_TIP },
        })
        window.check:SetScript("OnClick", function(self)
            ns.db.settings.export.names = self:GetChecked() and true or false
            E.Refresh()
        end)
        E.window = window
    end
    window.check:SetChecked(ns.db.settings.export.names)
    E.Refresh()
    window:Show()
    window:SelectAll()
end

function E.Refresh()
    local window = E.window
    if not window then
        return
    end
    local text, matches, weeks = E.Build(ns.db.settings.export.names)
    window:SetText(text)
    window.count:SetText(L.EXPORT_COUNT:format(matches, weeks))
    window:SelectAll()
end
