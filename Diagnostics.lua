-- Battle Ledger Forever: /blf check, a text to copy for the next developer.
--
-- It fills the "to check in the game" list of the roadmap: versions, which
-- functions and events the client has and the last values they gave, the
-- rank, the weekly cap and the Call to Arms with their source, the fields of
-- the scoreboard, the battleground list, what the matches measured, the
-- game templates used by the windows, and the last 200 lines of the internal
-- log. It never contains a character name.

local _, ns = ...
local L = ns.L

local Dg = {}
ns.Diagnostics = Dg

-- Functions whose behavior on Forever is not verified, or that the add-on
-- relies on.
local FUNCTIONS = {
    "GetMaxBattlefieldID", "GetBattlefieldStatus", "GetBattlefieldTimeWaited", "GetBattlefieldEstimatedWaitTime",
    "GetBattlefieldPortExpiration", "GetNumGroupMembers", "FlashClientIcon", "PlaySound",
    "C_PvP.GetScoreInfoByPlayerGuid", "C_PvP.GetBattlegroundInfo", "GetNumBattlegroundTypes",
    "C_MajorFactions.GetMajorFactionProgressionInfo", "C_MajorFactions.GetTotalReputationForRenownLevel",
    "C_Calendar.OpenCalendar", "C_Calendar.GetDayEvent", "C_Calendar.GetNumDayEvents", "C_Calendar.GetMonthInfo",
    "C_DateAndTime.GetCurrentCalendarTime", "C_DateAndTime.GetSecondsUntilWeeklyReset", "GetQuestResetTime",
    "GetPVPLifetimeStats", "GetPVPSessionStats", "GetPVPYesterdayStats", "GetPVPThisWeekStats",
    "GetPVPLastWeekStats", "GetStatistic", "GetCurrentArenaSeason", "GetServerTime", "issecretvalue",
    "C_AddOns.GetAddOnMetadata", "C_AddOns.IsAddOnLoaded", "Settings.RegisterCanvasLayoutCategory",
    "Settings.OpenToCategory", "AddonCompartmentFrame", "UIErrorsFrame", "SOUNDKIT",
    "C_XMLUtil.GetTemplateInfo", "MenuUtil.CreateContextMenu", "PanelTemplates_SetTab", "PanelTemplates_TabResize",
    "ButtonFrameTemplate_HidePortrait",
}

local SOUND_NAMES = { "PVP_THROUGH_QUEUE", "READY_CHECK", "RAID_WARNING", "ALARM_CLOCK_WARNING_3" }

-- A global, or a field of a global table ("C_PvP.GetScoreInfoByPlayerGuid").
local function Lookup(path)
    local value = _G
    for part in path:gmatch("[^%.]+") do
        if type(value) ~= "table" then
            return nil
        end
        value = value[part]
    end
    return value
end

local function Value(value)
    return ns.SafeText(value)
end

local function YesNo(flag)
    return flag and "yes" or "no"
end

local function Median(values)
    return ns.Median(values)
end

---------------------------------------------------------------------------
-- Sections
---------------------------------------------------------------------------
local function Versions(add)
    local version, build, buildDate, toc = ns.SafeCall(GetBuildInfo)
    add("Battle Ledger Forever %s; game %s (build %s, %s); interface %s; language %s",
        ns.AddonVersion(), Value(version), Value(build), Value(buildDate), Value(toc), ns.Locale())
    add("time %s; season %s; week key %s; weekly reset in %s s; daily reset in %s s",
        date("%Y-%m-%d %H:%M:%S"), Value(ns.CurrentSeason()), Value(ns.WeekKey()),
        Value(ns.SecondsUntilWeeklyReset()), Value(ns.SecondsUntilDailyReset()))
    add("in battleground: %s; in combat: %s", YesNo(ns.InBattleground()), YesNo(ns.InCombat()))
end

local function Functions(add)
    add("")
    add("[functions]")
    local missing = {}
    for _, name in ipairs(FUNCTIONS) do
        if Lookup(name) == nil then
            missing[#missing + 1] = name
        end
    end
    add("missing: %s", #missing > 0 and table.concat(missing, ", ") or "none")
    local queue = {}
    for name, value in pairs(ns.Queue.diag) do
        queue[#queue + 1] = name .. "=" .. value
    end
    table.sort(queue)
    add("last queue values: %s", #queue > 0 and table.concat(queue, ", ") or "none yet")
    add("queue api missing: %s", YesNo(ns.Queue.apiMissing))
    local sounds = {}
    for _, name in ipairs(SOUND_NAMES) do
        local id = type(SOUNDKIT) == "table" and SOUNDKIT[name]
        sounds[#sounds + 1] = name .. "=" .. Value(id)
    end
    add("sounds: %s", table.concat(sounds, ", "))
end

local function Events(add)
    add("")
    add("[events]")
    local accepted, refused = {}, {}
    for event, ok in pairs(ns.eventStatus) do
        if ok then
            accepted[#accepted + 1] = event
        else
            refused[#refused + 1] = event
        end
    end
    table.sort(accepted)
    table.sort(refused)
    add("refused by the client: %s", #refused > 0 and table.concat(refused, ", ") or "none")
    add("registered: %d", #accepted)
    add("PVP_MATCH_ACTIVE seen: %s", YesNo(ns.Matches.diag.matchActiveSeen))
end

local function RankState(add)
    add("")
    add("[rank]")
    local s, hidden = ns.Rank.Read()
    if not s then
        add("rank: %s", hidden and "hidden (secret values)" or "not read")
        s = ns.Rank.GetState()
        if s then
            add("last known: rank %s, total %s (saved %s)", Value(s.rank), Value(s.total),
                s.time and date("%Y-%m-%d %H:%M", s.time) or "?")
        end
    else
        add("rank %s/%s, earned %s/%s, season total %s", Value(s.rank), Value(s.maxRank), Value(s.earned),
            Value(s.threshold), Value(s.total))
        add("season week %s, cap rank %s (total %s), left this week %s, capped %s", Value(s.week),
            Value(s.capRank), Value(s.capTotal), Value(s.weekLeft), YesNo(s.capped))
    end
    add("rank table source: %s", Value(ns.Rank.tableSource))
    local totals, differs = {}, false
    for rank = 1, ns.D.MAX_RANK do
        local total = ns.Rank.TotalForRank(rank)
        totals[#totals + 1] = Value(total)
        if total ~= ns.D.TotalForRank(rank) then
            differs = true
        end
    end
    add("rank totals: %s (%s)", table.concat(totals, ","), differs and "DIFFERENT from the built-in table"
        or "same as the built-in table")
    local weeks = {}
    for _, item in ipairs(ns.Rank.Weeks()) do
        local w = item.data
        if #weeks < 6 then
            weeks[#weeks + 1] = string.format("%s: week %s, cap rank %s (prev %s), cta %s (%s), from %s to %s",
                date("%Y-%m-%d", item.key), Value(w.seasonWeek), Value(w.capRank), Value(w.prevCapRank),
                Value(w.cta), Value(w.ctaSource), Value(w.ctaStart), Value(w.ctaEnd))
        end
    end
    for _, line in ipairs(weeks) do
        add("week %s", line)
    end
end

local function CallToArms(add)
    add("")
    add("[call to arms]")
    local _, all = ns.BG.List()
    local holiday, source = ns.BG.GetHoliday(all)
    add("now: %s (source %s)", holiday and holiday.name or "none", Value(source))
    add("calendar read: %s, update event seen: %s, last scan: %s", YesNo(ns.BG.calendarReady),
        YesNo(ns.BG.calendarSeen), Value(ns.BG.lastScan))
    add("holiday titles today: %s", Value(ns.BG.calendarTitles))
    local found = ns.BG.calendarHoliday
    if found then
        add("calendar holiday: %s, from %s to %s", Value(found.name), Value(found.start), Value(found.finish))
    end
    add("flagged by the game list (isHoliday): %s", Value(ns.BG.GameFlags(all)))
    local override = ns.db.ctaOverride
    if type(override) == "table" then
        add("set by hand: %s until %s", override.none and "none" or Value(override.name or override.key),
            override.expires and date("%Y-%m-%d %H:%M", override.expires) or "?")
    end
end

local function Battlegrounds(add)
    add("")
    add("[battlegrounds]")
    for i, bg in ipairs(ns.BG.ReadList()) do
        add("%d. %s; list mapID %s; can enter %s; holiday flag %s", i, bg.name, Value(bg.listMapID),
            YesNo(bg.canEnter), YesNo(bg.flaggedHoliday))
    end
    local keys = {}
    for key, name in pairs(ns.db.bgNames) do
        keys[#keys + 1] = tostring(key) .. "=" .. tostring(name)
    end
    table.sort(keys)
    add("keys recorded: %s", #keys > 0 and table.concat(keys, ", ") or "none")
end

local function Scoreboard(add)
    add("")
    add("[scoreboard]")
    add("last read: %s", Value(ns.Matches.diag.score))
    add("fields: %s", Value(ns.db.diag.scoreFields))
end

-- What the matches measured: points per battleground, result and Call to
-- Arms (all matches, not only since "forget"), and honor.
local function Measures(add)
    add("")
    add("[measures]")
    local points, honor = {}, {}
    for _, m in ipairs(ns.db.matches) do
        if ns.Stats.IsLearnable(m) then
            local slot = m.key .. " " .. m.result .. (m.cta and " cta" or "") .. " lvl" .. tostring(m.level or "?")
            points[slot] = points[slot] or {}
            table.insert(points[slot], m.gain)
        end
        if m.key and type(m.honor) == "number" and (m.result == "win" or m.result == "loss") then
            local slot = m.key .. " " .. m.result
            honor[slot] = honor[slot] or {}
            table.insert(honor[slot], m.honor)
        end
    end
    local function dump(label, set)
        local slots = {}
        for slot in pairs(set) do
            slots[#slots + 1] = slot
        end
        table.sort(slots)
        if #slots == 0 then
            add("%s: none", label)
        end
        for _, slot in ipairs(slots) do
            local values = set[slot]
            local sorted = ns.SortedCopy(values)
            add("%s %s: n=%d median=%s min=%s max=%s", label, slot, #values, Value(Median(values)),
                Value(sorted[1]), Value(sorted[#sorted]))
        end
    end
    dump("points", points)
    dump("honor", honor)
end

local function Data(add)
    add("")
    add("[data]")
    local db = ns.db
    local characters, ignored = 0, 0
    for _, entry in pairs(db.characters) do
        if type(entry) == "table" then
            characters = characters + 1
            if entry.ignored then
                ignored = ignored + 1
            end
        end
    end
    local weeks = 0
    for _ in pairs(db.weeks) do
        weeks = weeks + 1
    end
    local outcomes = {}
    for _, q in ipairs(db.queues) do
        if q.outcome then
            outcomes[q.outcome] = (outcomes[q.outcome] or 0) + 1
        end
    end
    local outcomeText = {}
    for outcome, n in pairs(outcomes) do
        outcomeText[#outcomeText + 1] = outcome .. "=" .. n
    end
    table.sort(outcomeText)
    add("data version %s; matches %d; queues %d (%s); weeks %d; characters %d (ignored %d)",
        Value(db.version), #db.matches, #db.queues, table.concat(outcomeText, ", "), weeks, characters, ignored)
    local waiting, shared = ns.Import.PendingParts()
    add("matches waiting for their character (RPF): %d; first name shared by several characters: %d", waiting,
        shared)
    for _, which in ipairs({ "hkf", "rpf" }) do
        local status = ns.Import.Status(which)
        local imported = type(status.imported) == "table" and status.imported or nil
        local fields = {}
        for k, v in pairs(imported or {}) do
            fields[#fields + 1] = k .. "=" .. Value(v)
        end
        table.sort(fields)
        add("%s: loaded %s, data found %s, import %s", which, YesNo(status.loaded), YesNo(status.available),
            #fields > 0 and table.concat(fields, ", ") or "never")
    end
    add("community: %d players, used %s; measures since %s", ns.Share.ContributorCount(),
        YesNo(ns.Stats.UseCommunity()), db.measuresFrom and date("%Y-%m-%d %H:%M", db.measuresFrom) or "start")
    local settings = db.settings
    add("settings: minimap %s, pvp button %s (frame %s, attached %s), counter %s, tag sound %s (%s), cap alert %s",
        YesNo(settings.minimap.shown), YesNo(settings.pvpButton.shown), Value(settings.pvpButton.frame),
        Value(select(2, ns.UI.PvPButton())), YesNo(settings.counter.shown), YesNo(settings.alerts.tagSound),
        Value(settings.alerts.tagSoundChoice), YesNo(settings.alerts.cap))
end

-- Which of the game's templates and art the windows use (false: missing,
-- the add-on draws its own), where the window is, and the PvP window found.
local function Interface(add)
    add("")
    add("[interface]")
    local UI = ns.UI
    for _, list in ipairs({ { "templates", UI.templates }, { "art", UI.art } }) do
        local names = {}
        for name, used in pairs(list[2]) do
            names[#names + 1] = name .. "=" .. YesNo(used)
        end
        table.sort(names)
        add("%s: %s", list[1], #names > 0 and table.concat(names, ", ") or "none used yet")
    end
    local frame, name, forced = UI.PvPFrame()
    local window = UI.frame
    add("window: shown %s, mode %s, tab %s, size %sx%s; with the PvP tab %s",
        YesNo(UI.IsShown()), Value(UI.Mode()), Value(UI.CurrentTab()),
        Value(window and math.floor(window:GetWidth() + 0.5)), Value(window and math.floor(window:GetHeight() + 0.5)),
        YesNo(ns.db.settings.window.withPvP))
    add("PvP window: %s (found %s, chosen by hand %s, shown %s); tabs column %s", Value(name), YesNo(frame ~= nil),
        YesNo(forced), YesNo(frame ~= nil and frame:IsVisible()), YesNo(UI.FrameByName("CharacterFrameModeTabs")))
end

local function Log(add)
    add("")
    add("[log]")
    for _, line in ipairs(ns.LogLines()) do
        add("%s", line)
    end
end

-- The whole text.
function Dg.Build()
    local lines = {}
    local function add(fmt, ...)
        local ok, text = pcall(string.format, fmt, ...)
        lines[#lines + 1] = ok and text or fmt
    end
    for _, section in ipairs({ Versions, Functions, Events, RankState, CallToArms, Battlegrounds, Scoreboard,
        Measures, Data, Interface, Log }) do
        local ok, err = pcall(section, add)
        if not ok then
            add("error in a section: %s", tostring(err))
        end
    end
    return table.concat(lines, "\n"), #lines
end

function Dg.Show()
    local window = Dg.window
    if not window then
        window = ns.UI.TextWindow({
            name = "BattleLedgerForeverCheck",
            title = L.CHECK_TITLE,
            hint = L.CHECK_HINT,
            readOnly = true,
        })
        Dg.window = window
    end
    local text, count = Dg.Build()
    window:SetText(text)
    window.count:SetText(tostring(count))
    window:Show()
    window:SelectAll()
    ns.Log("check", "diagnostic shown")
end
