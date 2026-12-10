-- Battle Ledger Forever: core.
-- Helpers shared by every file: secret values, formatting, events, timers,
-- the saved data and its migrations, the character being played, the daily
-- and weekly resets, and the internal log shown by /blf check.
--
-- The game can return "secret" values in place of real ones (in combat, in
-- instances, for enemy units in battlegrounds...). A secret value cannot be
-- compared, not even to nil, nor added nor formatted: every value read from
-- the game goes through IsUsable, Number or String before it is used.

local ADDON_NAME, ns = ...
local L = ns.L

ns.ADDON_NAME = ADDON_NAME
ns.TITLE = "Battle Ledger Forever" -- the same in every language
ns.VERSION = "1.0.0"
ns.DB_VERSION = 2
ns.RANK_FACTION_ID = 2800 -- the PvP rank is the renown of this major faction

---------------------------------------------------------------------------
-- Secret values and safe calls
---------------------------------------------------------------------------
function ns.IsSecret(value)
    return issecretvalue ~= nil and issecretvalue(value) and true or false
end

-- True when the value exists and can be read. Checked in this order because
-- a secret value cannot even be compared to nil.
function ns.IsUsable(value)
    return not ns.IsSecret(value) and value ~= nil
end

local function PassResults(ok, ...)
    if ok then
        return ...
    end
    return nil
end

-- Calls fn if it exists, and returns nil instead of raising an error.
function ns.SafeCall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    return PassResults(pcall(fn, ...))
end

-- A usable, finite number, or nil.
function ns.Number(value)
    if not ns.IsUsable(value) then
        return nil
    end
    local n = tonumber(value)
    if not n or n ~= n or n == math.huge or n == -math.huge then
        return nil
    end
    return n
end

-- A usable number above zero, or nil.
function ns.PositiveNumber(value)
    local n = ns.Number(value)
    if n and n > 0 then
        return n
    end
    return nil
end

-- A usable number of zero or more, or nil.
function ns.NonNegative(value)
    local n = ns.Number(value)
    if n and n >= 0 then
        return n
    end
    return nil
end

-- A usable, non-empty string, or nil.
function ns.String(value)
    if ns.IsUsable(value) and type(value) == "string" and value ~= "" then
        return value
    end
    return nil
end

-- A usable boolean (true or false), or nil.
function ns.Bool(value)
    if ns.IsUsable(value) and type(value) == "boolean" then
        return value
    end
    return nil
end

-- A usable table, or nil.
function ns.Table(value)
    if ns.IsUsable(value) and type(value) == "table" then
        return value
    end
    return nil
end

---------------------------------------------------------------------------
-- Numbers, lists and texts
---------------------------------------------------------------------------
function ns.Round(n)
    return math.floor(n + 0.5)
end

function ns.Clamp(n, lo, hi)
    if n < lo then
        return lo
    elseif n > hi then
        return hi
    end
    return n
end

function ns.SortedCopy(values)
    local sorted = {}
    for i, value in ipairs(values) do
        sorted[i] = value
    end
    table.sort(sorted)
    return sorted
end

-- Median of a list of numbers (rounded to the unit when there are two middle values).
function ns.Median(values)
    local sorted = ns.SortedCopy(values)
    local n = #sorted
    if n == 0 then
        return nil
    elseif n % 2 == 1 then
        return sorted[(n + 1) / 2]
    end
    return math.floor((sorted[n / 2] + sorted[n / 2 + 1]) / 2 + 0.5)
end

function ns.Mean(values)
    local n = #values
    if n == 0 then
        return nil
    end
    local sum = 0
    for _, v in ipairs(values) do
        sum = sum + v
    end
    return sum / n
end

-- Adds a value to a set kept as a ";"-separated string (easy to read in the
-- saved variables and in the export).
function ns.AddToSet(set, value)
    if type(value) ~= "string" or value == "" then
        return set
    end
    if type(set) ~= "string" or set == "" then
        return value
    end
    for item in (set .. ";"):gmatch("(.-);") do
        if item == value then
            return set
        end
    end
    return set .. ";" .. value
end

-- Accented letters of the Latin-1 range, after the UTF-8 lead byte 0xC3.
local FOLD_C3 = {}
do
    local map = {
        [0x80] = "a", [0x81] = "a", [0x82] = "a", [0x83] = "a", [0x84] = "a", [0x85] = "a", [0x86] = "ae",
        [0x87] = "c", [0x88] = "e", [0x89] = "e", [0x8A] = "e", [0x8B] = "e", [0x8C] = "i", [0x8D] = "i",
        [0x8E] = "i", [0x8F] = "i", [0x90] = "d", [0x91] = "n", [0x92] = "o", [0x93] = "o", [0x94] = "o",
        [0x95] = "o", [0x96] = "o", [0x98] = "o", [0x99] = "u", [0x9A] = "u", [0x9B] = "u", [0x9C] = "u",
        [0x9D] = "y", [0x9F] = "ss",
    }
    for byte, letter in pairs(map) do
        FOLD_C3[string.char(0xC3, byte)] = letter
        if byte <= 0x9E and byte ~= 0x9F then
            FOLD_C3[string.char(0xC3, byte + 0x20)] = letter
        end
    end
    FOLD_C3[string.char(0xC3, 0xBF)] = "y"
end

-- Lower case, without accents, for comparing names typed by the player with
-- the game's names: "Îles des Sombrelances" and "iles des sombrelances" match.
function ns.Fold(text)
    if type(text) ~= "string" then
        return ""
    end
    text = text:gsub("\195[\128-\191]", FOLD_C3)
    text = text:gsub("\197\146", "oe"):gsub("\197\147", "oe"):gsub("\197\184", "y")
    text = text:gsub("\226\128\153", "'"):gsub("\226\128\152", "'"):gsub("\194\160", " ")
    return (text:lower():gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

-- "1 234" (French) or "1,234" (English).
function ns.FormatNumber(n)
    n = ns.Number(n)
    if not n then
        return "-"
    end
    n = math.floor(n + 0.5)
    if BreakUpLargeNumbers then
        local ok, s = pcall(BreakUpLargeNumbers, n)
        if ok and type(s) == "string" then
            return s
        end
    end
    local s = tostring(n)
    local sign, digits = s:match("^(%-?)(%d+)$")
    if not digits then
        return s
    end
    local sep = L.THOUSANDS
    digits = digits:reverse():gsub("(%d%d%d)", "%1" .. sep):reverse()
    if digits:sub(1, #sep) == sep then
        digits = digits:sub(#sep + 1)
    end
    return sign .. digits
end

-- "2 d 5 h", "1 h 05 min", "12 min" (at least 1 min).
function ns.FormatTime(seconds)
    seconds = ns.PositiveNumber(seconds)
    if not seconds then
        return "-"
    end
    local days = math.floor(seconds / 86400)
    local hours = math.floor((seconds % 86400) / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    if days > 0 then
        return L.TIME_DH:format(days, hours)
    elseif hours > 0 then
        return L.TIME_HM:format(hours, minutes)
    end
    return L.TIME_M:format(math.max(minutes, 1))
end

-- Short durations: "45 s" below a minute, then like FormatTime.
function ns.FormatShortTime(seconds)
    seconds = ns.NonNegative(seconds)
    if not seconds then
        return "-"
    end
    if seconds < 60 then
        return L.TIME_S:format(math.floor(seconds))
    end
    return ns.FormatTime(seconds)
end

-- "12:34" for a countdown.
function ns.FormatClock(seconds)
    seconds = ns.NonNegative(seconds) or 0
    seconds = math.floor(seconds)
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

function ns.FormatPercent(fraction)
    fraction = ns.Number(fraction)
    if not fraction then
        return "-"
    end
    return L.PERCENT:format(math.floor(fraction * 100 + 0.5))
end

function ns.FormatDate(t, format)
    t = ns.Number(t)
    if not t then
        return "-"
    end
    return date(format or L.DATE_FORMAT, t)
end

function ns.Colorize(text, color)
    return string.format("|cff%02x%02x%02x%s|r", math.floor(color[1] * 255 + 0.5),
        math.floor(color[2] * 255 + 0.5), math.floor(color[3] * 255 + 0.5), text)
end

ns.COLORS = {
    WHITE = { 1, 1, 1 },
    SOFT = { 0.8, 0.8, 0.8 },
    GREY = { 0.55, 0.55, 0.55 },
    GOLD = { 1, 0.82, 0 },
    GREEN = { 0.25, 1, 0.25 },
    RED = { 1, 0.35, 0.35 },
    ORANGE = { 1, 0.6, 0.2 },
    BLUE = { 0.45, 0.75, 1 },
    BG_PART = { 0.85, 0.3, 0.25 },
    WORLD_PART = { 0.3, 0.6, 0.95 },
}

-- Yellow star (raid target icon) marking the Call to Arms battleground: the
-- game's font draws some symbols badly, textures are safe.
ns.STAR = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:0|t"
ns.ICON = "Interface\\Icons\\INV_Misc_Book_09"

function ns.ClassColor(class)
    local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if type(color) == "table" and type(color.r) == "number" then
        return { color.r, color.g, color.b }
    end
    return ns.COLORS.WHITE
end

---------------------------------------------------------------------------
-- Chat and internal log
---------------------------------------------------------------------------
function ns.Print(msg)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cffffd100" .. ns.TITLE .. "|r" .. L.COLON .. msg)
    end
end

-- The last lines of the log are kept in the saved variables for /blf check:
-- queue and match events with their time, and the results of reads. No
-- character name is ever written to it.
local LOG_SIZE = 200
local earlyLog = {}

local function SafeText(value)
    if ns.IsSecret(value) then
        return "<secret>"
    elseif value == nil then
        return "nil"
    end
    return tostring(value)
end
ns.SafeText = SafeText

function ns.Log(category, fmt, ...)
    local args = {}
    for i = 1, select("#", ...) do
        args[i] = SafeText((select(i, ...)))
    end
    local ok, text = pcall(string.format, fmt, unpack(args, 1, select("#", ...)))
    if not ok then
        text = fmt
    end
    local line = date("%m-%d %H:%M:%S") .. " " .. category .. " " .. text
    local db = ns.db
    if not db then
        table.insert(earlyLog, line)
        return
    end
    local log = db.diag.log
    local pos = (db.diag.pos or 0) % LOG_SIZE + 1
    log[pos] = line
    db.diag.pos = pos
end

-- The log lines, oldest first.
function ns.LogLines()
    local db = ns.db
    local out = {}
    if not db then
        return out
    end
    local log, pos = db.diag.log, db.diag.pos or 0
    for i = 1, LOG_SIZE do
        local line = log[(pos + i - 1) % LOG_SIZE + 1]
        if line then
            table.insert(out, line)
        end
    end
    return out
end

---------------------------------------------------------------------------
-- Events, messages between files, timers
---------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
local handlers = {}
local listeners = {}
ns.eventStatus = {} -- event -> true if the client accepted it (for /blf check)

local function ReportError(err)
    local handler = geterrorhandler and geterrorhandler()
    if handler then
        handler(err)
    end
end

function ns.RegisterEvent(event, fn)
    local list = handlers[event]
    if not list then
        list = {}
        handlers[event] = list
        -- An event the client does not know raises an error: it is noted for
        -- the diagnostics and the rest of the add-on keeps working.
        ns.eventStatus[event] = pcall(eventFrame.RegisterEvent, eventFrame, event) and true or false
    end
    table.insert(list, fn)
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    if not list then
        return
    end
    for i = 1, #list do
        local ok, err = pcall(list[i], ...)
        if not ok then
            ReportError(err)
        end
    end
end)

-- Messages between the files of the add-on ("MATCH_RECORDED", ...).
function ns.Listen(message, fn)
    local list = listeners[message]
    if not list then
        list = {}
        listeners[message] = list
    end
    table.insert(list, fn)
end

function ns.Fire(message, ...)
    local list = listeners[message]
    if not list then
        return
    end
    for i = 1, #list do
        local ok, err = pcall(list[i], ...)
        if not ok then
            ReportError(err)
        end
    end
end

function ns.After(delay, fn)
    if C_Timer and C_Timer.After then
        C_Timer.After(delay, fn)
    else
        fn()
    end
end

function ns.NewTicker(interval, fn)
    if C_Timer and C_Timer.NewTicker then
        return C_Timer.NewTicker(interval, fn)
    end
    return nil
end

-- Runs fn once, "delay" seconds after the first call: frequent events
-- (UPDATE_FACTION, UPDATE_BATTLEFIELD_STATUS) are grouped into one refresh.
local pendingDebounce = {}
function ns.Debounce(key, delay, fn)
    if pendingDebounce[key] then
        return
    end
    pendingDebounce[key] = true
    ns.After(delay, function()
        pendingDebounce[key] = nil
        fn()
    end)
end

---------------------------------------------------------------------------
-- Game information
---------------------------------------------------------------------------
function ns.AddonVersion()
    local getMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local version = ns.String(ns.SafeCall(getMetadata, ADDON_NAME, "Version"))
    return version or ns.VERSION
end

function ns.GameBuild()
    local version, build = ns.SafeCall(GetBuildInfo)
    version, build = ns.String(version), ns.SafeText(build)
    if version then
        return version .. (build ~= "nil" and ("." .. build) or "")
    end
    return nil
end

function ns.InterfaceVersion()
    local _, _, _, toc = ns.SafeCall(GetBuildInfo)
    return ns.Number(toc)
end

function ns.Locale()
    return ns.String(ns.SafeCall(GetLocale)) or "enUS"
end

function ns.CurrentSeason()
    return ns.PositiveNumber(ns.SafeCall(GetCurrentArenaSeason))
end

function ns.InCombat()
    return ns.SafeCall(InCombatLockdown) == true
end

function ns.GetInstance()
    if not GetInstanceInfo then
        return nil
    end
    local ok, name, instanceType, _, _, _, _, _, instanceID = pcall(GetInstanceInfo)
    if not ok then
        return nil
    end
    return name, instanceType, instanceID
end

function ns.InBattleground()
    local _, instanceType = ns.GetInstance()
    if ns.IsUsable(instanceType) and instanceType == "pvp" then
        return true
    end
    local isBattleground = C_PvP and ns.SafeCall(C_PvP.IsBattleground)
    return ns.IsUsable(isBattleground) and isBattleground == true
end

---------------------------------------------------------------------------
-- Resets, days and weeks
---------------------------------------------------------------------------
local SECONDS_PER_DAY = 86400
local SECONDS_PER_WEEK = 7 * SECONDS_PER_DAY
ns.SECONDS_PER_WEEK = SECONDS_PER_WEEK

function ns.SecondsUntilWeeklyReset()
    return ns.PositiveNumber(C_DateAndTime and ns.SafeCall(C_DateAndTime.GetSecondsUntilWeeklyReset))
end

function ns.NextWeeklyResetTime()
    return time() + (ns.SecondsUntilWeeklyReset() or SECONDS_PER_WEEK)
end

-- The next weekly reset, rounded to the hour: identifies the current week
-- (the same key as Rank Points Forever, so its data can be imported).
function ns.WeekKey(offsetWeeks)
    local seconds = ns.SecondsUntilWeeklyReset()
    if not seconds then
        return nil
    end
    return math.floor((time() + seconds) / 3600 + 0.5) * 3600 + (offsetWeeks or 0) * SECONDS_PER_WEEK
end

-- Seconds until the next daily reset, or nil when the client doesn't say.
function ns.SecondsUntilDailyReset()
    local seconds
    if C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset then
        seconds = ns.Number(ns.SafeCall(C_DateAndTime.GetSecondsUntilDailyReset))
    end
    if not seconds and GetQuestResetTime then
        seconds = ns.Number(ns.SafeCall(GetQuestResetTime))
    end
    if seconds and seconds > 0 and seconds <= SECONDS_PER_DAY then
        return seconds
    end
    return nil
end

-- Name of the game day "daysAgo" days before the current one, as Honorable
-- Kills Forever does. A day runs from one daily reset to the next, so a
-- session that goes past midnight stays on the same day. It is named after
-- the date, in server time, that holds its middle: a day that starts at 4am
-- on the 24th is the 24th.
function ns.GetDayKey(daysAgo)
    local year, month, day, secondsToday
    local now = C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime
        and ns.SafeCall(C_DateAndTime.GetCurrentCalendarTime)
    if not ns.IsSecret(now) and type(now) == "table" then
        year, month, day = ns.Number(now.year), ns.Number(now.month), ns.Number(now.monthDay)
        local hour, minute = ns.Number(now.hour), ns.Number(now.minute)
        if hour and minute then
            secondsToday = hour * 3600 + minute * 60
        end
    end
    if not (year and month and day and secondsToday) then
        -- Computer date and time instead.
        local t = date("*t")
        year, month, day = t.year, t.month, t.day
        secondsToday = t.hour * 3600 + t.min * 60 + t.sec
    end
    -- How many days the middle of the current server day is from today: -1
    -- between midnight and a reset in the early morning, for example.
    local shift = 0
    local untilReset = ns.SecondsUntilDailyReset()
    if untilReset then
        shift = math.floor((secondsToday + untilReset - SECONDS_PER_DAY / 2) / SECONDS_PER_DAY)
    end
    -- At noon, daylight saving time changes, made at night, cannot shift the date.
    return date("%Y-%m-%d", time({
        year = year, month = month, day = day + shift - (daysAgo or 0), hour = 12,
    }))
end

-- Game day of a past moment (for imported matches): days are counted back
-- from the next daily reset, 24 hours each.
function ns.DayKeyForTime(t)
    t = ns.Number(t)
    if not t then
        return nil
    end
    local untilReset = ns.SecondsUntilDailyReset()
    if not untilReset then
        return date("%Y-%m-%d", t)
    end
    local nextReset = time() + untilReset
    local daysAgo = math.floor((nextReset - t - 1) / SECONDS_PER_DAY)
    if daysAgo < 0 then
        daysAgo = 0
    end
    return ns.GetDayKey(daysAgo)
end

---------------------------------------------------------------------------
-- Saved data
---------------------------------------------------------------------------
-- Fills in the missing values of a settings table from its defaults, so that
-- settings added later need no migration.
function ns.ApplyDefaults(target, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            if type(target[key]) ~= "table" then
                target[key] = {}
            end
            ns.ApplyDefaults(target[key], value)
        elseif target[key] == nil then
            target[key] = value
        end
    end
    return target
end

-- Migrations from one version of the data to the next: MIGRATIONS[n] turns
-- version n into version n + 1. Version 1 is the first one.
local MIGRATIONS = {}
ns.MIGRATIONS = MIGRATIONS

-- 1 -> 2 (the new window): three tabs instead of six, two filters in the
-- Statistics tab, no more History and Kills tabs, a new place for the PvP
-- button. The matches and the days of honorable kills are all kept. It runs
-- before the defaults are applied: nothing is sure to be there.
local OLD_TABS = { battlegrounds = "statistics", characters = "characters" }
local CHARACTER_COLUMNS = { name = true, level = true, rank = true, cap = true, kills = true }
MIGRATIONS[1] = function(db)
    local settings = type(db.settings) == "table" and db.settings or nil
    if settings then
        if type(settings.window) == "table" then
            settings.window.tab = OLD_TABS[settings.window.tab] or "summary"
        end
        local filters = settings.filters
        if type(filters) == "table" then
            filters.history = nil
            if type(filters.bg) == "table" then
                filters.bg.faction, filters.bg.cta, filters.bg.bg = nil, nil, nil
            end
        end
        settings.kills = nil
        local characters = settings.characters
        if type(characters) == "table" and not CHARACTER_COLUMNS[characters.sort] then
            characters.sort, characters.desc = "rank", true
        end
    end
    if type(db.positions) == "table" then
        for key in pairs(db.positions) do
            if type(key) == "string" and key:match("^pvp:") then
                db.positions[key] = nil
            end
        end
    end
end

local function Migrate(db)
    local version = tonumber(db.version) or ns.DB_VERSION
    while version < ns.DB_VERSION do
        local step = MIGRATIONS[version]
        if step then
            step(db)
        end
        version = version + 1
    end
    db.version = math.max(version, tonumber(db.version) or 0)
end

local ID_CHARS = "0123456789abcdefghijklmnopqrstuvwxyz"

-- Anonymous identifier of the account in share codes, drawn at random once.
local function NewContributorId()
    local seed = (time() % 100000) + math.floor((ns.SafeCall(GetTime) or 0) * 1000) % 100000
    local id = {}
    for i = 1, 8 do
        local index = (math.random(0, 35) + seed * i) % 36 + 1
        id[i] = ID_CHARS:sub(index, index)
        seed = math.floor(seed / 7) + i
    end
    return table.concat(id)
end
ns.NewContributorId = NewContributorId

function ns.InitDB()
    if ns.db then
        return ns.db
    end
    local fresh = type(BattleLedgerForeverDB) ~= "table"
    if fresh then
        BattleLedgerForeverDB = {}
    end
    local db = BattleLedgerForeverDB
    if fresh or not db.version then
        db.version = ns.DB_VERSION
    end
    Migrate(db)
    for _, key in ipairs({
        "settings", "positions", "characters", "matches", "queues", "weeks", "bgNames", "bgAliases",
        "community", "imports", "diag", "charIds",
    }) do
        if type(db[key]) ~= "table" then
            db[key] = {}
        end
    end
    if type(db.diag.log) ~= "table" then
        db.diag.log = {}
    end
    ns.ApplyDefaults(db.settings, ns.D.SETTINGS)
    if type(db.contributorId) ~= "string" or not db.contributorId:match("^[0-9a-z]+$") then
        db.contributorId = NewContributorId()
    end
    db.created = db.created or time()
    ns.db = db
    ns.isFirstRun = fresh
    for _, line in ipairs(earlyLog) do
        table.insert(db.diag.log, line)
    end
    earlyLog = {}
    ns.Log("core", "init version %s, db %s, fresh %s", ns.AddonVersion(), db.version, fresh)
    return db
end

-- Stable number of a character, used instead of its name in exports.
function ns.CharacterNumber(key)
    local db = ns.db
    if not (db and key) then
        return nil
    end
    local n = db.charIds[key]
    if not n then
        db.nextCharId = (db.nextCharId or 0) + 1
        n = db.nextCharId
        db.charIds[key] = n
    end
    return n
end

---------------------------------------------------------------------------
-- Characters
---------------------------------------------------------------------------
-- WoW Forever has no realms: since its 2026-11-20 hotfix GetRealmName()
-- returns "". Its characters have a first name and a surname instead, and
-- UnitName() returns the surname where other clients return the realm. A
-- full name is unique in a region, so characters are saved under
-- "Name Surname" (the same key as Honorable Kills Forever).
function ns.MakeKey(info)
    if info.surname then
        return info.name .. " " .. info.surname
    elseif info.realm and info.realm ~= "" then
        return info.name .. "-" .. info.realm
    end
    return info.name
end

-- The first name of a character key: "Name Surname", "Name-Realm",
-- "rpf:Name" or "Name (RPF)" all give "Name".
function ns.FirstName(key)
    if type(key) ~= "string" then
        return nil
    end
    local rpf = key:match("^rpf:(.+)$")
    if rpf then
        return rpf
    end
    return key:match("^([^%s%-]+)") or key
end

-- True when a saved entry is the current character under an older key:
-- saved with the realm WoW Forever returned before the hotfix, or without
-- the surname. What is missing on either side is not compared.
function ns.IsCurrentCharacter(entry, info)
    info = info or ns.charInfo
    if not info or entry.name ~= info.name then
        return false
    end
    if entry.class and info.class and entry.class ~= info.class then
        return false
    end
    if entry.surname and info.surname then
        return entry.surname == info.surname
    end
    if entry.surname or info.surname then
        return true -- WoW Forever: the realm means nothing there
    end
    local realm = entry.realm or ""
    return realm == "" or (info.realm or "") == "" or realm == info.realm
end

-- Adds the days of an older entry, keeping the highest count of each day.
function ns.MergeDays(into, days)
    if type(days) ~= "table" then
        return into
    end
    into = into or {}
    for day, count in pairs(days) do
        count = tonumber(count)
        if count and count > (tonumber(into[day]) or 0) then
            into[day] = count
        end
    end
    return into
end

-- Matches, finished queues and numbers saved under an old key move to the new one.
function ns.RenameCharacterKey(oldKey, newKey)
    local db = ns.db
    if oldKey == newKey then
        return 0
    end
    local moved = 0
    for _, m in ipairs(db.matches) do
        if m.char == oldKey then
            m.char = newKey
            moved = moved + 1
        end
    end
    for _, q in ipairs(db.queues) do
        if q.char == oldKey then
            q.char = newKey
        end
    end
    if db.charIds[oldKey] and not db.charIds[newKey] then
        db.charIds[newKey] = db.charIds[oldKey]
    end
    db.charIds[oldKey] = nil
    return moved
end

-- Merges the current character's older entries into its entry: the highest
-- kill count is kept (a lifetime count never goes down), the days are merged,
-- and the matches follow.
local function MergeOldEntries()
    local db, key = ns.db, ns.charKey
    local current = db.characters[key]
    local merged = false
    for otherKey, entry in pairs(db.characters) do
        if otherKey ~= key and type(entry) == "table" and ns.IsCurrentCharacter(entry) then
            current = current or {}
            local count = tonumber(entry.kills)
            if count and (not tonumber(current.kills) or count > tonumber(current.kills)) then
                current.kills = count
            end
            current.days = ns.MergeDays(current.days, entry.days)
            current.ignored = current.ignored or entry.ignored
            if entry.firstSeen and (not current.firstSeen or entry.firstSeen < current.firstSeen) then
                current.firstSeen = entry.firstSeen
            end
            if type(entry.rank) == "table" and (type(current.rank) ~= "table"
                or (entry.rank.time or 0) > (current.rank.time or 0)) then
                current.rank = entry.rank
            end
            current.class = current.class or entry.class
            current.level = math.max(tonumber(current.level) or 0, tonumber(entry.level) or 0)
            if current.level == 0 then
                current.level = nil
            end
            db.characters[otherKey] = nil -- clearing fields is allowed during pairs()
            ns.RenameCharacterKey(otherKey, key)
            merged = true
            ns.Log("char", "merged an older entry of the current character")
        end
    end
    if merged then
        db.characters[key] = current
    end
end

-- Reads the character's name. Hidden or not loaded yet: tried again later.
function ns.InitCharacter()
    if ns.charKey then
        return ns.charKey
    end
    if not UnitName then
        return nil
    end
    local name, surname = UnitName("player")
    if not ns.String(name) or name == UNKNOWNOBJECT then
        return nil
    end
    if not ns.IsUsable(surname) or surname == "" then
        surname = nil
    end
    local realm = ns.String(ns.SafeCall(GetRealmName)) or ""
    local _, class = ns.SafeCall(UnitClass, "player")
    class = ns.String(class)
    ns.charInfo = { name = name, surname = surname, realm = realm, class = class }
    ns.charKey = ns.MakeKey(ns.charInfo)
    if ns.db then
        MergeOldEntries()
        local entry = ns.Char()
        entry.firstSeen = entry.firstSeen or time()
        ns.UpdateCharacter()
        ns.Fire("CHARACTER_READY", ns.charKey)
    end
    return ns.charKey
end

-- The current character's record, created on first use.
function ns.Char()
    local db, key = ns.db, ns.charKey
    if not (db and key) then
        return nil
    end
    local entry = db.characters[key]
    if type(entry) ~= "table" then
        entry = {}
        db.characters[key] = entry
    end
    local info = ns.charInfo
    entry.name, entry.surname, entry.realm = info.name, info.surname, info.realm
    entry.class = info.class or entry.class
    return entry
end

-- Level, faction and time of the last connection of the current character.
function ns.UpdateCharacter()
    local entry = ns.Char()
    if not entry then
        return
    end
    local level = ns.PositiveNumber(ns.SafeCall(UnitLevel, "player"))
    if level then
        entry.level = level
    end
    local faction = ns.String(ns.SafeCall(UnitFactionGroup, "player"))
    if faction == "Alliance" or faction == "Horde" then
        entry.faction = faction
    end
    entry.lastSeen = time()
end

-- The faction of the current character ("Alliance" or "Horde"), or nil.
function ns.PlayerFaction()
    local faction = ns.String(ns.SafeCall(UnitFactionGroup, "player"))
    if faction == "Alliance" or faction == "Horde" then
        return faction
    end
    local entry = ns.Char()
    return entry and entry.faction
end

function ns.PlayerLevel()
    local level = ns.PositiveNumber(ns.SafeCall(UnitLevel, "player"))
    if level then
        return level
    end
    local entry = ns.Char()
    return entry and entry.level
end

function ns.CharacterName(key)
    if type(key) ~= "string" then
        return "?"
    end
    local rpf = key:match("^rpf:(.+)$")
    if rpf then
        return L.RPF_CHARACTER:format(rpf)
    end
    return key
end

---------------------------------------------------------------------------
-- Session: starts at login, not at a /reload
---------------------------------------------------------------------------
local function StartSession(isInitialLogin)
    local entry = ns.Char()
    if not entry then
        return
    end
    if isInitialLogin or type(entry.session) ~= "table" then
        local today = ns.Number(ns.SafeCall(GetPVPSessionStats))
        entry.session = { start = time(), day = ns.GetDayKey(0), kills = today }
        ns.Log("core", "session start")
    end
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
ns.RegisterEvent("ADDON_LOADED", function(name)
    if ns.String(name) == ADDON_NAME then
        ns.InitDB()
        ns.Fire("DB_READY")
    end
end)

ns.RegisterEvent("PLAYER_LOGIN", function()
    ns.InitDB()
    ns.loggedIn = true
    ns.InitCharacter()
    ns.Fire("LOGIN")
end)

ns.RegisterEvent("PLAYER_ENTERING_WORLD", function(isInitialLogin, isReloadingUi)
    -- Unreadable flags count as "not a login, not a reload".
    isInitialLogin, isReloadingUi = ns.Bool(isInitialLogin) or false, ns.Bool(isReloadingUi) or false
    ns.InitDB()
    if not ns.charKey then
        ns.InitCharacter()
    end
    StartSession(isInitialLogin and not isReloadingUi)
    ns.UpdateCharacter()
    ns.Fire("ENTERING_WORLD", isInitialLogin, isReloadingUi)
end)

-- The name can be hidden at login: tried again when the game is ready.
ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if not ns.charKey and ns.loggedIn then
        ns.InitCharacter()
    end
    ns.Fire("COMBAT_ENDED")
end)

ns.RegisterEvent("PLAYER_LEVEL_UP", function()
    ns.After(1, ns.UpdateCharacter)
end)

ns.RegisterEvent("PLAYER_LOGOUT", function()
    local entry = ns.Char()
    if entry then
        entry.lastSeen = time()
    end
end)
