-- Battle Ledger Forever: battlegrounds, their keys, and the Call to Arms.
--
-- The list of battlegrounds is read from the game, never written here. A
-- battleground's key is its instance identifier (8th value of
-- GetInstanceInfo inside it), or its name when the identifier is missing:
-- identifiers don't depend on the client language, which share codes need.
-- The game's list gives another identifier (mapID) that may not be the
-- instance one: the add-on learns the link the first time the battleground
-- is played, and keeps it in bgAliases.
--
-- The Call to Arms battleground of the week gives more points. The game does
-- not flag it in the list (isHoliday was empty in Rank Points Forever's
-- measures): the calendar is the reliable source. A manual setting
-- (/blf cta) overrides both until the weekly reset.

local _, ns = ...
local L = ns.L

local B = {}
ns.BG = B

B.calendarHoliday = nil -- Call to Arms found in today's calendar: { key, name, day, start, finish }
B.calendarTitles = nil  -- titles of today's holidays, kept as raw data
B.calendarReady = false -- the calendar has been read this session
B.calendarSeen = false  -- CALENDAR_UPDATE_EVENT_LIST received this session
B.lastScan = nil        -- diagnostics: result of the last calendar scan

---------------------------------------------------------------------------
-- Keys and names
---------------------------------------------------------------------------
-- Name of a battleground key, in the language it was last seen in.
-- Names of the game's list by key, for keys never played (filled by
-- ReadList with the list's identifiers, and by List with the keys they lead
-- to), and the keys the list does not know (until the next List()).
local listNames, listMisses = {}, {}

function B.Name(key)
    if type(key) ~= "string" then
        return "?"
    end
    local db = ns.db
    local name = db and db.bgNames[key]
    if type(name) == "string" then
        return name
    end
    local byName = key:match("^name:(.+)$")
    if byName then
        return byName
    end
    if not listNames[key] and not listMisses[key] then
        B.List()
        if not listNames[key] then
            listMisses[key] = true
        end
    end
    return listNames[key] or key
end

-- Key of a battleground name: the key already used for it, else the
-- instance identifier the built-in values know (the identifier of the game's
-- list may not be the instance's), else its entry in the game's list.
function B.KeyForName(name)
    local db = ns.db
    if not ns.String(name) then
        return nil
    end
    local folded = ns.Fold(name)
    if db then
        -- A list identifier known to lead to an instance gives the instance.
        local function Resolved(key)
            local alias = db.bgAliases[key]
            return type(alias) == "string" and alias or key
        end
        for key, known in pairs(db.bgNames) do
            if known == name then
                return Resolved(key)
            end
        end
        for key, known in pairs(db.bgNames) do
            if type(known) == "string" and ns.Fold(known) == folded then
                return Resolved(key)
            end
        end
    end
    local seed = ns.D.FindBattleground(nil, name)
    if seed and seed.instanceID then
        return tostring(seed.instanceID)
    end
    for _, bg in ipairs(B.ReadList()) do
        if bg.listMapID and ns.Fold(bg.name) == folded then
            local alias = db and db.bgAliases[tostring(bg.listMapID)]
            return type(alias) == "string" and alias or tostring(bg.listMapID)
        end
    end
    return nil
end

-- Key of a battleground of the game's list (mapID and name).
function B.ResolveKey(mapID, name)
    local id = ns.PositiveNumber(mapID)
    local db = ns.db
    if id and db and type(db.bgAliases[tostring(id)]) == "string" then
        return db.bgAliases[tostring(id)]
    end
    local hasName = ns.String(name)
    if hasName then
        local key = B.KeyForName(name)
        if key then
            return key
        end
    end
    if id then
        return tostring(id)
    end
    if hasName then
        return "name:" .. name
    end
    return nil
end

-- Key of the battleground the character is in.
function B.InstanceKey(instanceID, name)
    local id = ns.PositiveNumber(instanceID)
    if id then
        return tostring(id)
    end
    return B.ResolveKey(nil, name)
end

-- Remembers the name of an instance key, and links the game's list entry of
-- the same name to it when their identifiers differ.
function B.LearnInstance(key, name)
    local db = ns.db
    if not (db and key) then
        return
    end
    if ns.String(name) then
        db.bgNames[key] = name
    end
    local folded = ns.String(name) and ns.Fold(name)
    if not folded then
        return
    end
    local oldKeys = {}
    for _, bg in ipairs(B.ReadList()) do
        local listKey = bg.listMapID and tostring(bg.listMapID)
        if listKey and ns.Fold(bg.name) == folded and listKey ~= key and db.bgAliases[listKey] ~= key then
            db.bgAliases[listKey] = key
            oldKeys[listKey] = true
            ns.Log("bg", "list id %s is instance %s (%s)", listKey, key, name)
        end
    end
    -- Records saved under another key of the same battleground move to the
    -- instance key: the list's identifier (queues, and matches without an
    -- instance identifier) and "name:<name>" (imported matches).
    local moved = 0
    for _, list in ipairs({ db.queues, db.matches }) do
        for _, record in ipairs(list) do
            local old = record.key
            local byName = type(old) == "string" and old:match("^name:(.+)$")
            if old ~= key and (oldKeys[old] or (byName and ns.Fold(byName) == folded)) then
                record.key = key
                moved = moved + 1
            end
        end
    end
    if moved > 0 then
        if ns.Stats then
            ns.Stats.Invalidate()
        end
        ns.Log("bg", "%d records moved to instance %s", moved, key)
    end
end

---------------------------------------------------------------------------
-- List
---------------------------------------------------------------------------
-- The game's list, as it is: name, list identifier and flags.
function B.ReadList()
    local list = {}
    local count = ns.PositiveNumber(ns.SafeCall(GetNumBattlegroundTypes))
    if not (count and C_PvP) then
        return list
    end
    for i = 1, math.min(count, 50) do
        local info = ns.SafeCall(C_PvP.GetBattlegroundInfo, i)
        if type(info) == "table" and not ns.IsSecret(info) then
            local name = ns.String(info.name)
            local isRandom = ns.IsUsable(info.isRandom) and info.isRandom == true
            local isTraining = ns.IsUsable(info.isTrainingGround) and info.isTrainingGround == true
            if name and not isRandom and not isTraining then
                local listMapID = ns.PositiveNumber(info.mapID)
                table.insert(list, {
                    name = name,
                    listMapID = listMapID,
                    canEnter = not (ns.IsUsable(info.canEnter) and info.canEnter == false),
                    flaggedHoliday = ns.IsUsable(info.isHoliday) and info.isHoliday == true,
                })
                if listMapID then
                    listNames[tostring(listMapID)] = name
                end
            end
        end
    end
    return list
end

-- Returns the battlegrounds the character can enter (in the game's order)
-- and all of them. Each entry has key, name, canEnter, flaggedHoliday,
-- listMapID and the built-in values found for it (seed).
function B.List()
    listMisses = {}
    local all, seen = {}, {}
    for _, bg in ipairs(B.ReadList()) do
        local key = B.ResolveKey(bg.listMapID, bg.name)
        if key and not seen[key] then
            seen[key] = true
            bg.key = key
            bg.seed = ns.D.FindBattleground(key, bg.name)
            listNames[key] = bg.name
            table.insert(all, bg)
        end
    end
    -- No list from the game yet: the battlegrounds recorded before.
    if #all == 0 and ns.db then
        for key, name in pairs(ns.db.bgNames) do
            if type(name) == "string" and not seen[key] then
                seen[key] = true
                table.insert(all, { key = key, name = name, canEnter = true, seed = ns.D.FindBattleground(key, name) })
            end
        end
        table.sort(all, function(a, b)
            return a.name < b.name
        end)
    end
    local shown = {}
    for _, bg in ipairs(all) do
        if bg.canEnter then
            table.insert(shown, bg)
        end
    end
    if #shown == 0 then
        shown = all
    end
    return shown, all
end

-- The entry of a key in the list, or a minimal one.
function B.Entry(key)
    local _, all = B.List()
    for _, bg in ipairs(all) do
        if bg.key == key then
            return bg
        end
    end
    return { key = key, name = B.Name(key), canEnter = true, seed = ns.D.FindBattleground(key, B.Name(key)) }
end

-- A battleground typed by the player: a number of the list, or part of a
-- name, without caring about capitals or accents.
function B.FindByArg(arg, all)
    all = all or select(2, B.List())
    arg = ns.Fold(arg or "")
    if arg == "" then
        return nil
    end
    local index = tonumber(arg)
    if index and all[index] then
        return all[index]
    end
    for _, bg in ipairs(all) do
        if ns.Fold(bg.name) == arg then
            return bg
        end
    end
    for _, bg in ipairs(all) do
        if ns.Fold(bg.name):find(arg, 1, true) then
            return bg
        end
    end
    return nil
end

---------------------------------------------------------------------------
-- Call to Arms
---------------------------------------------------------------------------
local function Today()
    local now = C_DateAndTime and ns.SafeCall(C_DateAndTime.GetCurrentCalendarTime)
    if type(now) == "table" and not ns.IsSecret(now) then
        local y, m, d = ns.Number(now.year), ns.Number(now.month), ns.Number(now.monthDay)
        if y and m and d then
            return string.format("%04d-%02d-%02d", y, m, d), { year = y, month = m, monthDay = d,
                hour = ns.Number(now.hour) or 0, minute = ns.Number(now.minute) or 0 }
        end
    end
    return nil
end
B.Today = Today

local function Minutes(t)
    if type(t) ~= "table" then
        return 0
    end
    return (ns.Number(t.hour) or 0) * 60 + (ns.Number(t.minute) or 0)
end

local function CalendarTimeText(t)
    if type(t) ~= "table" then
        return nil
    end
    local y, m, d = ns.Number(t.year), ns.Number(t.month), ns.Number(t.monthDay)
    if not (y and m and d) then
        return nil
    end
    return string.format("%04d-%02d-%02d %02d:%02d", y, m, d, ns.Number(t.hour) or 0, ns.Number(t.minute) or 0)
end

-- Looks for the Call to Arms in today's calendar: a holiday whose title
-- contains a battleground name ("Appel aux armes : goulet des Chanteguerres",
-- "Call to Arms: Warsong Gulch"), compared without capitals or accents.
-- Also keeps today's holiday titles and the holiday's start and end.
function B.ScanCalendar(all)
    all = all or select(2, B.List())
    B.calendarHoliday, B.calendarTitles = nil, nil
    if not (C_Calendar and C_Calendar.GetNumDayEvents and C_Calendar.GetDayEvent and C_Calendar.GetMonthInfo) then
        B.calendarReady = true -- nothing to wait for
        B.lastScan = "no calendar API"
        return
    end
    local ok, err = pcall(function()
        local day, now = Today()
        if not day then
            B.lastScan = "no date"
            return
        end
        -- Calendar days are counted from the month the calendar shows.
        local shown = C_Calendar.GetMonthInfo(0)
        if type(shown) ~= "table" or not ns.Number(shown.year) or not ns.Number(shown.month) then
            B.lastScan = "no month"
            return
        end
        local offset = (now.year - shown.year) * 12 + (now.month - shown.month)
        local count = ns.Number(C_Calendar.GetNumDayEvents(offset, now.monthDay))
        if not count then
            B.lastScan = "events hidden"
            return
        end
        local nowMinutes = Minutes(now)
        local holidays = 0
        for i = 1, count do
            local event = C_Calendar.GetDayEvent(offset, now.monthDay, i)
            if type(event) == "table" and not ns.IsSecret(event) and ns.String(event.title)
                and ns.IsUsable(event.calendarType) and event.calendarType == "HOLIDAY" then
                holidays = holidays + 1
                -- A holiday shows on its first and last days even outside its hours.
                local active = true
                local sequence = ns.String(event.sequenceType)
                if sequence == "START" then
                    active = nowMinutes >= Minutes(event.startTime)
                elseif sequence == "END" then
                    active = nowMinutes < Minutes(event.endTime)
                end
                if active then
                    B.calendarTitles = ns.AddToSet(B.calendarTitles, event.title)
                    local title = ns.Fold(event.title)
                    for _, bg in ipairs(all) do
                        if title:find(ns.Fold(bg.name), 1, true) then
                            B.calendarHoliday = {
                                key = bg.key, name = bg.name, day = day,
                                start = CalendarTimeText(event.startTime), finish = CalendarTimeText(event.endTime),
                            }
                        end
                    end
                end
            end
        end
        -- Before the calendar is loaded, it has no event at all.
        if B.calendarSeen or holidays > 0 then
            B.calendarReady = true
        end
        B.lastScan = string.format("%s: %d events, %d holidays, Call to Arms %s", day, count, holidays,
            B.calendarHoliday and B.calendarHoliday.name or "none")
    end)
    if not ok then
        B.lastScan = "error: " .. tostring(err)
    end
end

-- Returns the Call to Arms battleground (an entry of the list) and how it
-- was found: "manual", "game" or "calendar".
function B.GetHoliday(all)
    all = all or select(2, B.List())
    local db = ns.db
    local override = db and db.ctaOverride
    if type(override) == "table" then
        if not override.expires or time() >= override.expires then
            db.ctaOverride = nil
        elseif override.none then
            return nil, "manual"
        else
            for _, bg in ipairs(all) do
                if bg.key == override.key or (override.name and ns.Fold(bg.name) == ns.Fold(override.name)) then
                    return bg, "manual"
                end
            end
            return { key = override.key, name = override.name or B.Name(override.key), canEnter = true }, "manual"
        end
    end
    for _, bg in ipairs(all) do
        if bg.flaggedHoliday then
            return bg, "game"
        end
    end
    local found = B.calendarHoliday
    if found and found.day == Today() then
        for _, bg in ipairs(all) do
            if bg.key == found.key or ns.Fold(bg.name) == ns.Fold(found.name) then
                return bg, "calendar"
            end
        end
    end
    return nil
end

-- True when the Call to Arms is known for sure (found, set by hand, or the
-- calendar has been read and has none). False when the calendar could still
-- name one: the match must be checked again after leaving.
function B.IsHolidayKnown(all)
    local holiday, source = B.GetHoliday(all)
    return holiday ~= nil or source == "manual" or B.calendarReady
end

-- Names of the battlegrounds the game flags as Call to Arms (raw data).
function B.GameFlags(all)
    local flags
    for _, bg in ipairs(all or {}) do
        if bg.flaggedHoliday then
            flags = ns.AddToSet(flags, bg.name)
        end
    end
    return flags
end

-- /blf cta: none, auto, or a battleground, until the weekly reset.
function B.SetOverride(arg)
    local db = ns.db
    local folded = ns.Fold(arg or "")
    if folded == "auto" then
        db.ctaOverride = nil
        return "auto"
    elseif folded == "none" or folded == "aucun" or folded == "aucune" then
        db.ctaOverride = { none = true, expires = ns.NextWeeklyResetTime() }
        return "none"
    end
    local bg = B.FindByArg(arg)
    if not bg then
        return nil
    end
    db.ctaOverride = { key = bg.key, name = bg.name, expires = ns.NextWeeklyResetTime() }
    return "set", bg
end

-- /blf cta and the Call to Arms menu of the Summary tab: sets it until the
-- weekly reset ("none", "auto" or a battleground) and returns the mode and
-- the message to show.
function B.ApplyOverride(arg)
    local mode, bg = B.SetOverride(arg)
    if not mode then
        return nil, L.CTA_ERR
    end
    if mode == "auto" and not ns.InBattleground() then
        B.ScanCalendar()
    end
    ns.Rank.RecordWeek()
    ns.Log("cta", "set by hand: %s", mode)
    ns.Fire("CTA_CHANGED")
    if mode == "auto" then
        return mode, L.CTA_AUTO
    elseif mode == "none" then
        return mode, L.CTA_SET_NONE
    end
    return mode, L.CTA_SET:format(bg.name)
end

function B.SourceText(source)
    if source == "manual" then
        return L.SOURCE_MANUAL
    elseif source == "calendar" then
        return L.SOURCE_CALENDAR
    elseif source == "calendar-late" then
        return L.SOURCE_CALENDAR_LATE
    elseif source == "game" then
        return L.SOURCE_GAME
    end
    return L.UNKNOWN
end

local function Rescan()
    if ns.InBattleground() then
        B.scanAfterLeaving = true
        return
    end
    B.scanAfterLeaving = false
    B.ScanCalendar()
    ns.Rank.RecordWeek()
    ns.Fire("CTA_CHANGED")
end
B.Rescan = Rescan

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
ns.Listen("LOGIN", function()
    -- Loads the calendar, where the Call to Arms is listed.
    if C_Calendar and C_Calendar.OpenCalendar then
        local ok = pcall(C_Calendar.OpenCalendar)
        ns.Log("cta", "calendar opened: %s", ok)
    end
    -- A holiday can start or end during the session.
    ns.NewTicker(300, Rescan)
end)

ns.RegisterEvent("CALENDAR_UPDATE_EVENT_LIST", function()
    local wasReady = B.calendarReady
    B.calendarSeen = true
    if ns.InBattleground() then
        -- Read after leaving, as Rank Points Forever did.
        B.scanAfterLeaving = true
        return
    end
    Rescan()
    if B.calendarReady and not wasReady then
        ns.Log("cta", "calendar ready: %s", B.lastScan)
        ns.Fire("CALENDAR_READY")
    end
end)

ns.Listen("ENTERING_WORLD", function()
    if not ns.InBattleground() then
        local wasReady = B.calendarReady
        Rescan()
        if B.calendarReady and not wasReady then
            ns.Fire("CALENDAR_READY")
        end
    end
end)
