-- Battle Ledger Forever: honorable kills (the logic of Honorable Kills Forever).
--
-- Each character's lifetime count is saved when it logs in, for the account
-- total, and its kills are saved day by day ("days", the format of Honorable
-- Kills Forever), only for days with at least one kill. A day's count only
-- goes up. Ignored characters, a bank character for example, are left out of
-- the account total and of the account chart.

local _, ns = ...

local K = {}
ns.Kills = K

local STATISTIC_TOTAL_HK = 588 -- "Honorable kills" in the statistics panel
K.last = {}                    -- last values read, shown while the game hides them
K.hidden = false

-- A day's count only goes up: the highest value seen is kept.
local function SaveDay(entry, key, count)
    count = ns.Number(count)
    if count and count > 0 and count > (tonumber(entry.days[key]) or 0) then
        entry.days[key] = count
    end
end

-- Saves the current character's lifetime kills. A 0 never overwrites a
-- saved positive count, in case the server data is not loaded yet.
local function SaveCharacter(entry, lifetime)
    lifetime = ns.Number(lifetime)
    if not lifetime then
        return
    end
    if lifetime == 0 and (tonumber(entry.kills) or 0) > 0 then
        return
    end
    entry.kills = lifetime
end

-- Today's count and yesterday's: yesterday completes a day played without
-- the add-on, or when the game closed before saving.
local function SaveDays(entry, today, yesterday)
    if type(entry.days) ~= "table" then
        entry.days = {}
    end
    SaveDay(entry, ns.GetDayKey(0), today)
    SaveDay(entry, ns.GetDayKey(1), yesterday)
end

-- Reads the character's stats, saves its total and its counts per day, and
-- adds the account total. Hidden values keep the last ones known.
function K.Collect()
    local s = {}
    -- Only the first value is used: the second one is the highest PvP rank
    -- reached, not a count of dishonorable kills.
    local lifetime = ns.SafeCall(GetPVPLifetimeStats)
    local hidden = ns.IsSecret(lifetime)
    if not hidden and lifetime == nil and GetStatistic then
        lifetime = ns.Number(ns.SafeCall(GetStatistic, STATISTIC_TOTAL_HK))
    end
    local today = ns.SafeCall(GetPVPSessionStats)
    local yesterday = ns.SafeCall(GetPVPYesterdayStats)
    local thisWeek = ns.SafeCall(GetPVPThisWeekStats)
    local lastWeek = ns.SafeCall(GetPVPLastWeekStats)
    hidden = hidden or ns.IsSecret(today) or ns.IsSecret(yesterday)
    K.hidden = hidden

    s.lifetime = ns.Number(lifetime)
    s.today = ns.Number(today)
    s.yesterday = ns.Number(yesterday)
    s.thisWeek = ns.Number(thisWeek)
    s.lastWeek = ns.Number(lastWeek)

    local entry = ns.Char()
    if entry then
        SaveCharacter(entry, s.lifetime)
        SaveDays(entry, s.today, s.yesterday)
    end
    -- Keep the last values known for what could not be read now.
    for _, key in ipairs({ "lifetime", "today", "yesterday", "thisWeek", "lastWeek" }) do
        if s[key] == nil then
            s[key] = K.last[key]
        else
            K.last[key] = s[key]
        end
    end
    if s.lifetime == nil and entry then
        s.lifetime = tonumber(entry.kills)
    end
    s.account = K.AccountTotal()
    return s
end

function K.IsIgnored(key)
    local entry = ns.db and key and ns.db.characters[key]
    return type(entry) == "table" and entry.ignored and true or false
end

-- Sum of every tracked character, optionally leaving one out.
function K.AccountTotal(excludedKey)
    if not ns.db then
        return nil
    end
    local total = 0
    for key, entry in pairs(ns.db.characters) do
        if key ~= excludedKey and type(entry) == "table" and not entry.ignored then
            total = total + (tonumber(entry.kills) or 0)
        end
    end
    return total
end

-- Ignore or follow a character (a bank character, for example): an ignored
-- character is left out of the account total and of the account chart.
function K.SetIgnored(key, ignored)
    local entry = ns.db and key and ns.db.characters[key]
    if type(entry) ~= "table" then
        return false
    end
    entry.ignored = ignored and true or nil
    ns.Log("kills", "character %s", ignored and "ignored" or "followed")
    ns.Fire("KILLS_CHANGED")
    return true
end

-- Deletes a character's rank and kill data. Its matches stay in the history,
-- under its name. The character being played cannot be deleted.
function K.DeleteCharacter(key)
    local db = ns.db
    if not (db and key) or key == ns.charKey or type(db.characters[key]) ~= "table" then
        return false
    end
    db.characters[key] = nil
    ns.Stats.Invalidate()
    ns.Log("kills", "character deleted")
    ns.Fire("KILLS_CHANGED")
    return true
end

-- Characters, highest count first, then the ignored ones if asked.
function K.SortedCharacters(includeIgnored)
    local list = {}
    for key, entry in pairs(ns.db and ns.db.characters or {}) do
        if type(entry) == "table" and (includeIgnored or not entry.ignored) then
            table.insert(list, { key = key, entry = entry })
        end
    end
    table.sort(list, function(a, b)
        local ia, ib = a.entry.ignored and 1 or 0, b.entry.ignored and 1 or 0
        if ia ~= ib then
            return ia < ib
        end
        local ka, kb = tonumber(a.entry.kills) or 0, tonumber(b.entry.kills) or 0
        if ka ~= kb then
            return ka > kb
        end
        return a.key < b.key
    end)
    return list
end

-- Kills of a day: one character ("char") or the whole account ("account",
-- without the ignored characters).
local function DayCount(scope, day)
    if scope == "account" then
        local total = 0
        for _, entry in pairs(ns.db.characters) do
            if type(entry) == "table" and not entry.ignored and type(entry.days) == "table" then
                total = total + (tonumber(entry.days[day]) or 0)
            end
        end
        return total
    end
    local entry = ns.Char()
    return entry and type(entry.days) == "table" and tonumber(entry.days[day]) or 0
end

-- Kills made in battlegrounds on each day: the sum of the recorded matches'
-- kills. The kills of a battleground that was not recorded (add-on turned
-- off, disconnection) count as open world.
local function BattlegroundKillsByDay(scope, from)
    local byDay = {}
    local key = ns.charKey
    for i = #ns.db.matches, 1, -1 do
        local m = ns.db.matches[i]
        local hk = tonumber(m.hk)
        if m.day and m.day >= from and hk and hk > 0 then
            local include
            if scope == "account" then
                include = not K.IsIgnored(m.char)
            else
                include = m.char == key
            end
            if include then
                byDay[m.day] = (byDay[m.day] or 0) + hk
            end
        end
    end
    return byDay
end

-- The last "days" days, oldest first: { day, total, bg, world }.
function K.Series(scope, days)
    local list = {}
    if not ns.db then
        return list
    end
    days = days or 30
    local first = ns.GetDayKey(days - 1)
    local bgByDay = BattlegroundKillsByDay(scope, first)
    for ago = days - 1, 0, -1 do
        local day = ns.GetDayKey(ago)
        local total = DayCount(scope, day)
        local bg = bgByDay[day] or 0
        if bg > total then
            total = bg -- a day not saved by the game's count
        end
        table.insert(list, { day = day, total = total, bg = bg, world = total - bg })
    end
    return list
end

-- Totals of a series, best day and average per day played.
function K.Summary(series)
    local s = { total = 0, bg = 0, world = 0, played = 0, best = nil }
    for _, item in ipairs(series) do
        s.total = s.total + item.total
        s.bg = s.bg + item.bg
        s.world = s.world + item.world
        if item.total > 0 then
            s.played = s.played + 1
            if not s.best or item.total > s.best.total then
                s.best = item
            end
        end
    end
    s.average = s.played > 0 and s.total / s.played or nil
    return s
end

-- Best day ever recorded for a scope.
function K.BestDayEver(scope)
    local totals = {}
    local function add(entry)
        if type(entry.days) == "table" then
            for day, count in pairs(entry.days) do
                totals[day] = (totals[day] or 0) + (tonumber(count) or 0)
            end
        end
    end
    if scope == "account" then
        for _, entry in pairs(ns.db.characters) do
            if type(entry) == "table" and not entry.ignored then
                add(entry)
            end
        end
    else
        local entry = ns.Char()
        if entry then
            add(entry)
        end
    end
    local bestDay, bestCount
    for day, count in pairs(totals) do
        if not bestCount or count > bestCount or (count == bestCount and day > bestDay) then
            bestDay, bestCount = day, count
        end
    end
    return bestDay, bestCount
end

-- Kills of the day, to count the ones made during a match.
function K.Today()
    return ns.Number(ns.SafeCall(GetPVPSessionStats))
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local function Update()
    K.Collect()
    ns.Fire("KILLS_CHANGED")
end
K.Update = Update

-- The count is saved as soon as the character is known, even when its name
-- was hidden at login. Without a known character, the counts are still read
-- for the display.
ns.Listen("CHARACTER_READY", Update)
ns.Listen("LOGIN", function()
    if not ns.charKey then
        Update()
    end
end)
ns.RegisterEvent("PLAYER_PVP_KILLS_CHANGED", function()
    ns.Debounce("kills", 0.3, Update)
end)
-- Backup: the honorable kill message. The server may update the counts a
-- little after the message.
ns.RegisterEvent("CHAT_MSG_COMBAT_HONOR_GAIN", function()
    ns.Debounce("kills", 1, Update)
end)
ns.Listen("COMBAT_ENDED", function()
    if K.hidden then
        Update()
    end
end)
