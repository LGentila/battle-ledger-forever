-- Battle Ledger Forever: recording each battleground (the logic of Rank
-- Points Forever, tested in the game, with more data).
--
-- 1. Entering a battleground saves a snapshot in the character's record
--    ("pending"): season total, rank, weekly cap, season, week, level,
--    faction, Call to Arms, kills of the day, queue time. It survives a
--    /reload or a reconnection in the same match.
-- 2. At the end of the match (PVP_MATCH_COMPLETE): result, duration, and the
--    player's scoreboard line, read again 2 and 8 seconds later, when the
--    rank points arrive (all at once, at the end of the match).
-- 3. After leaving, the season total is read one last time (3 seconds
--    later, again after 12 seconds if no point had arrived) and the match is
--    recorded. Leaving before the end gives the result "left". A negative
--    gain means a new season: the match is kept, without gain.
-- 4. At the weekly cap, part of the points may have been lost: the match is
--    marked "capped" and not used as a measure.

local _, ns = ...
local L = ns.L

local M = {}
ns.Matches = M

local MAX_MATCHES = 5000
local SAME_MATCH_DELAY = 60 * 60   -- a match snapshot older than this is dropped
local FINALIZE_DELAY = 3           -- seconds after leaving before reading the points
local RETRY_DELAY = 12             -- second read if no points had arrived yet
local SCOREBOARD_CHECKS = { 2, 8 } -- seconds after the end of the match
local START_RETRIES = { 2, 10, 30, 90 } -- season total hidden when entering
local CTA_WAIT = 60                -- seconds to wait for the calendar after leaving
local CTA_FIX_WINDOW = 6 * 3600    -- a late calendar fixes matches this recent

M.MAX_MATCHES = MAX_MATCHES
M.diag = {}

local finalizeToken = 0
local deferredReports = {} -- matches whose chat line waits for the calendar

-- The team the player fights for in the battleground: 0 Horde, 1 Alliance.
local function MyTeamIndex()
    local index = ns.Number(ns.SafeCall(GetBattlefieldArenaFaction))
    if index == 0 or index == 1 then
        return index
    end
    local faction = ns.PlayerFaction()
    if faction == "Horde" then
        return 0
    elseif faction == "Alliance" then
        return 1
    end
    return nil
end
M.MyTeamIndex = MyTeamIndex

local function Pending()
    local data = ns.Char()
    return data and data.pending, data
end

---------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------
function M.ResultText(result)
    if result == "win" then
        return L.RESULT_WIN
    elseif result == "loss" then
        return L.RESULT_LOSS
    elseif result == "draw" then
        return L.RESULT_DRAW
    elseif result == "left" then
        return L.RESULT_LEFT
    end
    return L.RESULT_UNKNOWN
end

function M.ResultColor(result)
    if result == "win" then
        return ns.COLORS.GREEN
    elseif result == "loss" then
        return ns.COLORS.RED
    elseif result == "left" then
        return ns.COLORS.ORANGE
    end
    return ns.COLORS.GREY
end

-- Records this match broke in its battleground (account-wide), compared
-- with the matches recorded before it.
function M.BrokenRecords(record)
    local broken = {}
    local db = ns.db
    local best = { hk = nil, kb = nil, honor = nil, fastest = nil }
    local found = false
    for _, m in ipairs(db.matches) do
        if m ~= record and m.key == record.key then
            found = true
            local hk = tonumber(m.hkScore or m.hk)
            if hk and (not best.hk or hk > best.hk) then
                best.hk = hk
            end
            if m.kb and (not best.kb or m.kb > best.kb) then
                best.kb = m.kb
            end
            if m.honor and (not best.honor or m.honor > best.honor) then
                best.honor = m.honor
            end
            if m.result == "win" and m.duration and (not best.fastest or m.duration < best.fastest) then
                best.fastest = m.duration
            end
        end
    end
    if not found then
        return broken
    end
    local hk = tonumber(record.hkScore or record.hk)
    if hk and best.hk and hk > best.hk then
        table.insert(broken, L.RECORD_HK:format(hk))
    end
    if record.kb and best.kb and record.kb > best.kb then
        table.insert(broken, L.RECORD_KB:format(record.kb))
    end
    if record.honor and best.honor and record.honor > best.honor then
        table.insert(broken, L.RECORD_HONOR:format(ns.FormatNumber(record.honor)))
    end
    if record.result == "win" and record.duration and best.fastest and record.duration < best.fastest then
        table.insert(broken, L.RECORD_FASTEST:format(ns.FormatTime(record.duration)))
    end
    return broken
end

-- "Warsong Gulch, victory (Call to Arms): +150 rank points, +244 honor,
-- 67 HKs, 18 min. Rank 3 in 810 points."
function M.ReportLine(record, s)
    local head = ns.BG.Name(record.key) .. ", " .. M.ResultText(record.result)
    if record.cta then
        head = head .. " (" .. L.CTA_SHORT .. ")"
    end
    local parts = {}
    if record.seasonReset then
        table.insert(parts, L.LINE_SEASON_RESET)
    elseif record.gain then
        local points = L.LINE_POINTS:format("+" .. ns.FormatNumber(record.gain))
        if record.capped then
            points = points .. " " .. L.LINE_CAPPED_MARK
        end
        table.insert(parts, points)
    else
        table.insert(parts, L.LINE_POINTS_UNKNOWN)
    end
    if record.honor then
        table.insert(parts, L.LINE_HONOR:format("+" .. ns.FormatNumber(record.honor)))
    end
    local hk = record.hk or record.hkScore
    if hk then
        table.insert(parts, L.LINE_KILLS:format(ns.FormatNumber(hk)))
    end
    if record.duration then
        table.insert(parts, ns.FormatTime(record.duration))
    end
    local line = head .. L.COLON .. table.concat(parts, ", ") .. "."
    if s then
        local tail = {}
        if record.rankBefore and s.rank and s.rank > record.rankBefore then
            table.insert(tail, L.RANK_UP:format(s.rank))
        end
        if s.isMax then
            table.insert(tail, L.MAX_REACHED)
        elseif s.capped then
            table.insert(tail, L.CAPPED_SHORT)
        elseif s.remaining and s.rank then
            table.insert(tail, L.TO_GO:format(s.rank + 1, ns.FormatNumber(s.remaining)))
        end
        if #tail > 0 then
            line = line .. " " .. table.concat(tail, " ")
        end
    end
    local broken = M.BrokenRecords(record)
    if #broken > 0 then
        line = line .. " " .. L.RECORD_BROKEN:format(table.concat(broken, ", "))
    end
    return line
end

local reported = setmetatable({}, { __mode = "k" })

-- The end-of-match line in the chat, once per match. A match left before the
-- end without points has none.
local function Report(record, s)
    deferredReports[record] = nil
    if reported[record] then
        return
    end
    reported[record] = true
    if record.result == "left" and (record.gain or 0) <= 0 then
        return
    end
    if ns.db.settings.alerts.matchLine then
        ns.Print(M.ReportLine(record, s))
    end
end

---------------------------------------------------------------------------
-- Scoreboard
---------------------------------------------------------------------------
-- The player's line of the scoreboard: hidden while the match runs,
-- readable once it is over. Every field still missing is read again.
function M.ReadScoreboard(match)
    if not (C_PvP and UnitGUID) then
        return
    end
    local guid = ns.SafeCall(UnitGUID, "player")
    if not ns.IsUsable(guid) then
        M.diag.score = "guid hidden"
        return
    end
    local info = ns.SafeCall(C_PvP.GetScoreInfoByPlayerGuid, guid)
    if ns.IsSecret(info) then
        M.diag.score = "secret"
        return
    end
    if type(info) ~= "table" then
        M.diag.score = "none"
        return
    end
    local fields = {}
    for k, v in pairs(info) do
        if type(k) == "string" then
            table.insert(fields, ns.IsSecret(v) and (k .. "=secret") or k)
        end
    end
    table.sort(fields)
    M.diag.score = "read"
    ns.db.diag.scoreFields = table.concat(fields, ",")
    match.kb = match.kb or ns.NonNegative(info.killingBlows)
    match.deaths = match.deaths or ns.NonNegative(info.deaths)
    match.honor = match.honor or ns.NonNegative(info.honorGained)
    match.hkScore = match.hkScore or ns.NonNegative(info.honorableKills)
    match.damage = match.damage or ns.NonNegative(info.damageDone)
    match.healing = match.healing or ns.NonNegative(info.healingDone)
    match.scoreRead = (match.kb and match.deaths and match.honor) and true or nil
end

-- On the scoreboard: when the points arrive, and how long after the end.
local function ScoreboardCheck()
    local match = Pending()
    if not (match and match.endedAt) or not ns.InBattleground() then
        return
    end
    if not match.scoreRead then
        M.ReadScoreboard(match)
    end
    local s = ns.Rank.Read()
    if not (s and s.total and match.startTotal) then
        return
    end
    local gain = s.total - match.startTotal
    match.gainAtEnd = gain
    if gain ~= (match.gainInMatch or 0) and not match.creditDelay then
        match.creditDelay = math.max(time() - match.endedAt, 0)
    end
end

---------------------------------------------------------------------------
-- Late Call to Arms (the calendar was not read when the match started)
---------------------------------------------------------------------------
-- When the character enters a battleground right after logging in, the
-- calendar may not be loaded yet. Matches recorded then are checked again
-- once it is read, and their chat line waits for that check.
function M.ResolveCtaChecks(giveUp)
    local db = ns.db
    if not db then
        return
    end
    local ready = ns.BG.calendarReady
    local found = ready and ns.BG.calendarHoliday
    local changed = false
    local now = time()
    for i = #db.matches, math.max(1, #db.matches - 30), -1 do
        local m = db.matches[i]
        if m.ctaCheck then
            if ready then
                m.ctaCheck = nil
                if found and (m.time or 0) >= now - CTA_FIX_WINDOW then
                    if found.key == m.key or ns.Fold(found.name) == ns.Fold(ns.BG.Name(m.key)) then
                        m.cta = true
                        m.ctaBG = found.name
                        m.ctaSource = "calendar-late"
                        changed = true
                        ns.Log("cta", "match corrected: %s was the Call to Arms", ns.BG.Name(m.key))
                    elseif not m.ctaBG then
                        m.ctaBG = found.name
                        m.ctaSource = "calendar-late"
                    end
                end
                if deferredReports[m] then
                    Report(m, deferredReports[m] ~= true and deferredReports[m] or ns.Rank.Read())
                end
            elseif giveUp and deferredReports[m] then
                -- No calendar yet: the line is written now, the match can
                -- still be corrected later today.
                Report(m, deferredReports[m] ~= true and deferredReports[m] or ns.Rank.Read())
            end
        end
    end
    if changed then
        ns.Stats.Invalidate()
        ns.Fire("MATCHES_CHANGED")
    end
end

---------------------------------------------------------------------------
-- Recording
---------------------------------------------------------------------------
local Finalize

local function ScheduleFinalize(delay, isRetry)
    finalizeToken = finalizeToken + 1
    local token = finalizeToken
    if not (C_Timer and C_Timer.After) then
        Finalize(isRetry)
        return
    end
    C_Timer.After(delay, function()
        if token == finalizeToken then
            Finalize(isRetry)
        end
    end)
end

function M.AddMatch(match, s, gain)
    local db = ns.db
    local killsAfter = ns.Kills.Today()
    local kills
    if killsAfter and match.killsBefore and killsAfter >= match.killsBefore
        and match.dayBefore == ns.GetDayKey(0) then
        kills = killsAfter - match.killsBefore
    end
    local q = match.queue or {}
    local leftAt = match.leftAt or time()
    local record = {
        time = time(),
        start = match.enteredAt,
        ended = match.endedAt,
        left = leftAt,
        day = ns.GetDayKey(0),
        week = match.weekKey,
        season = match.season,
        seasonWeek = match.seasonWeek,
        char = ns.charKey,
        level = match.level,
        faction = match.faction,
        key = match.key,
        map = match.map,
        result = match.result,
        cta = match.cta and true or nil,
        ctaBG = match.ctaBG,
        ctaSource = match.ctaSource,
        ctaCheck = match.ctaCheck and true or nil,
        flags = match.flags,
        gainInMatch = match.gainInMatch,
        gainAtEnd = match.gainAtEnd,
        creditDelay = match.creditDelay,
        before = match.startTotal,
        after = s and s.total,
        rankBefore = match.startRank,
        rankAfter = s and s.rank,
        capRank = match.capRank,
        capTotal = match.capTotal,
        duration = match.duration,
        inBG = match.endedAt and match.enteredAt and (match.endedAt - match.enteredAt) or nil,
        stay = match.enteredAt and math.max(leftAt - match.enteredAt, 0) or nil,
        gates = match.gatesAt and match.enteredAt and (match.gatesAt - match.enteredAt) or nil,
        hk = kills,
        hkScore = match.hkScore,
        kb = match.kb,
        deaths = match.deaths,
        honor = match.honor,
        damage = match.damage,
        healing = match.healing,
        queueTime = q.tag and math.floor(q.tag + 0.5) or nil,
        queueSrc = q.src,
        queueEst = q.est and math.floor(q.est + 0.5) or nil,
        queues = q.count,
        group = q.group,
        requested = q.requested,
        build = match.build,
        version = match.version,
    }
    if gain then
        if gain < 0 then
            record.seasonReset = true -- new season: nothing to compare
        else
            record.gain = gain
        end
    end
    if s and (s.capped or s.isMax) then
        -- At the cap, part of the points may have been lost: recorded, but
        -- never used as a measure.
        record.capped = true
    end
    table.insert(db.matches, record)
    while #db.matches > MAX_MATCHES do
        table.remove(db.matches, 1)
    end
    if type(db.bgNames[match.key]) ~= "string" and ns.String(match.name) then
        db.bgNames[match.key] = match.name
    end
    ns.CharacterNumber(record.char)
    ns.Stats.Invalidate()
    ns.Log("match", "recorded %s %s gain %s honor %s capped %s cta %s%s", ns.BG.Name(record.key), record.result,
        record.gain or (record.seasonReset and "season reset") or "unknown", record.honor, record.capped,
        record.cta, record.ctaCheck and " (calendar check pending)" or "")
    ns.Fire("MATCH_RECORDED", record)
    return record
end

-- isRetry: second and last attempt. force: read now, even from inside a
-- battleground (a new match is starting before the last one was recorded).
Finalize = function(isRetry, force)
    local match, data = Pending()
    if not (match and match.result) then
        return
    end
    if not force and ns.InBattleground() then
        return
    end
    local s = ns.Rank.Read()
    if not (s and s.total) then
        if not (isRetry or force) then
            ScheduleFinalize(RETRY_DELAY, true)
            return
        end
        -- Still hidden: the match is kept without its points.
        data.pending = nil
        ns.Log("match", "season total unreadable after leaving")
        local record = M.AddMatch(match, nil, nil)
        Report(record, nil)
        return
    end
    local gain = match.startTotal and (s.total - match.startTotal) or nil
    if gain == 0 and not (isRetry or force) and not (s.capped or s.isMax) then
        -- The points may arrive a little after the match.
        ScheduleFinalize(RETRY_DELAY, true)
        return
    end
    data.pending = nil
    ns.Rank.Update()
    local record = M.AddMatch(match, s, gain)

    if record.ctaCheck then
        ns.BG.ScanCalendar()
        if ns.BG.calendarReady then
            deferredReports[record] = s
            M.ResolveCtaChecks()
        else
            deferredReports[record] = s
            ns.After(CTA_WAIT, function()
                M.ResolveCtaChecks(true)
            end)
        end
    else
        Report(record, s)
    end

    -- Weekly cap reached: one alert per character and per week.
    if s.capped and not s.isMax and s.weekKey and data.capAlertWeek ~= s.weekKey then
        data.capAlertWeek = s.weekKey
        ns.Fire("CAP_REACHED", s)
    end
end
M.Finalize = function(isRetry, force)
    return Finalize(isRetry, force)
end

-- The season total could not be read when entering: it does not change
-- during the match (the points arrive at the end), so it is read again.
local function RetryStartTotal()
    local match = Pending()
    if not match or match.startTotal or match.result or not ns.InBattleground() then
        return
    end
    local s = ns.Rank.Read()
    if s and s.total then
        match.startTotal = s.total
        match.startRank = match.startRank or s.rank
        match.capRank = match.capRank or s.capRank
        match.capTotal = match.capTotal or s.capTotal
        match.seasonWeek = match.seasonWeek or s.week
        ns.Log("match", "season total read late: %s", s.total)
    end
end

local function ScheduleStartRetries()
    for _, delay in ipairs(START_RETRIES) do
        ns.After(delay, RetryStartTotal)
    end
end

-- isReconnect: the character is back in the same match after a /reload or a
-- reconnection, not entering a new one.
function M.StartMatch(isReconnect)
    local data = ns.Char()
    if not data then
        return
    end
    local name, _, instanceID = ns.GetInstance()
    local key = ns.BG.InstanceKey(instanceID, name)
    if not key then
        ns.Log("match", "entered a battleground without a key")
        return
    end
    local match = data.pending
    if match then
        local fresh = match.enteredAt and time() - match.enteredAt < SAME_MATCH_DELAY
        if isReconnect and fresh and match.key == key then
            ns.Log("match", "back in the same match (%s)", ns.BG.Name(key))
            if not match.startTotal and not match.result then
                ScheduleStartRetries()
            end
            ns.Fire("MATCH_STARTED", match)
            return
        end
        if fresh then
            -- The previous match was not recorded yet: recorded now.
            match.result = match.result or "left"
            match.leftAt = match.leftAt or time()
            Finalize(true, true)
        end
        data.pending = nil
    end
    finalizeToken = finalizeToken + 1 -- cancels the timers of the previous match

    ns.Queue.Scan()
    local s = ns.Rank.Read()
    local hasName = ns.String(name)
    ns.BG.LearnInstance(key, hasName)
    local _, all = ns.BG.List()
    local holiday, source = ns.BG.GetHoliday(all)
    local isHoliday = holiday ~= nil and (holiday.key == key
        or (hasName ~= nil and ns.Fold(holiday.name) == ns.Fold(hasName)))
    local pending = {
        key = key,
        name = hasName or ns.BG.Name(key),
        map = ns.PositiveNumber(instanceID),
        startTotal = (s and s.total) or ns.Rank.lastTotal,
        startRank = s and s.rank,
        capRank = s and s.capRank,
        capTotal = s and s.capTotal,
        season = ns.CurrentSeason(),
        seasonWeek = s and s.week,
        weekKey = ns.WeekKey(),
        level = ns.PlayerLevel(),
        faction = ns.PlayerFaction(),
        cta = isHoliday or nil,
        ctaBG = holiday and holiday.name,
        ctaSource = holiday and source,
        ctaCheck = (not ns.BG.IsHolidayKnown(all)) or nil,
        flags = ns.BG.GameFlags(all),
        killsBefore = ns.Kills.Today(),
        dayBefore = ns.GetDayKey(0),
        enteredAt = time(),
        queue = ns.Queue.TakeEntered(key),
        build = ns.GameBuild(),
        version = ns.AddonVersion(),
    }
    data.pending = pending
    if not pending.startTotal then
        ScheduleStartRetries()
    end
    ns.Rank.RecordWeek()
    ns.Log("match", "start %s (instance key %s) total %s cta %s%s queue %s s", pending.name, key,
        pending.startTotal, pending.cta and "yes" or "no",
        pending.ctaCheck and " (calendar not read yet)" or "",
        pending.queue and pending.queue.tag and math.floor(pending.queue.tag) or "-")
    ns.Fire("MATCH_STARTED", pending)
end

function M.OnMatchComplete(winner, duration)
    local match = Pending()
    if not match or match.result then
        return
    end
    if not ns.IsUsable(winner) and C_PvP then
        winner = ns.SafeCall(C_PvP.GetActiveMatchWinner)
    end
    local mine = MyTeamIndex()
    winner = ns.Number(winner)
    if winner and mine then
        if winner == mine then
            match.result = "win"
        elseif winner == 0 or winner == 1 then
            match.result = "loss"
        else
            match.result = "draw"
        end
    else
        match.result = "unknown"
    end
    match.duration = ns.PositiveNumber(duration)
    match.endedAt = time()
    local s = ns.Rank.Read()
    if s and s.total and match.startTotal then
        match.gainInMatch = s.total - match.startTotal
    end
    M.ReadScoreboard(match)
    ns.Log("match", "end %s: %s, duration %s, gain so far %s, scoreboard %s", ns.BG.Name(match.key), match.result,
        match.duration, match.gainInMatch, M.diag.score)
    for _, delay in ipairs(SCOREBOARD_CHECKS) do
        ns.After(delay, function()
            if Pending() == match then
                ScoreboardCheck()
            end
        end)
    end
    ns.Fire("MATCH_ENDED", match)
end

function M.OnEnteringWorld(isInitialLogin, isReloadingUi)
    local data = ns.Char()
    if not data then
        return
    end
    if ns.InBattleground() then
        M.StartMatch(isInitialLogin or isReloadingUi)
        return
    end
    local match = data.pending
    if match then
        if match.enteredAt and time() - match.enteredAt < SAME_MATCH_DELAY * 2 then
            -- No result: the character left before the end. Still recorded.
            match.result = match.result or "left"
            match.leftAt = match.leftAt or time()
            ScheduleFinalize(FINALIZE_DELAY, false)
        else
            ns.Log("match", "dropped an old unfinished match")
            data.pending = nil
        end
    end
end

-- The match in progress for the windows: { key, name, since, ended }.
function M.Current()
    local match = Pending()
    if not match then
        return nil
    end
    return { key = match.key, name = match.name, since = match.enteredAt, ended = match.endedAt, result = match.result }
end

function M.Delete(record)
    local db = ns.db
    for i, m in ipairs(db.matches) do
        if m == record then
            table.remove(db.matches, i)
            ns.Stats.Invalidate()
            ns.Log("match", "deleted a match by hand")
            ns.Fire("MATCHES_CHANGED")
            return true
        end
    end
    return false
end

-- The last matches of a character, most recent first.
function M.Last(charKey, count)
    local list = {}
    local db = ns.db
    for i = #db.matches, 1, -1 do
        local m = db.matches[i]
        if not charKey or m.char == charKey then
            table.insert(list, m)
            if #list >= count then
                break
            end
        end
    end
    return list
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
ns.Listen("ENTERING_WORLD", function(isInitialLogin, isReloadingUi)
    M.OnEnteringWorld(isInitialLogin, isReloadingUi)
    -- At login, a discreet reminder if the character is already at the cap.
    if isInitialLogin and not isReloadingUi and not ns.InBattleground() then
        local data = ns.Char()
        local s = ns.Rank.Read()
        if data and s and s.capped and not s.isMax and s.weekKey then
            local first = data.capAlertWeek ~= s.weekKey
            data.capAlertWeek = s.weekKey
            if ns.db.settings.alerts.cap then
                ns.Print(L.CAP_REMINDER:format(ns.FormatTime(ns.SecondsUntilWeeklyReset())))
            end
            if first then
                ns.Log("rank", "already at the weekly cap at login")
            end
        end
    end
end)

ns.RegisterEvent("PVP_MATCH_COMPLETE", function(winner, duration)
    M.OnMatchComplete(winner, duration)
end)

-- Gates opening, if the client has this event (not verified on Forever).
ns.RegisterEvent("PVP_MATCH_ACTIVE", function()
    local match = Pending()
    M.diag.matchActiveSeen = true
    if match and not match.gatesAt and not match.result then
        match.gatesAt = time()
    end
end)

ns.RegisterEvent("UPDATE_FACTION", function()
    local match = Pending()
    if match and match.endedAt and ns.InBattleground() then
        ScoreboardCheck()
    elseif match and not match.startTotal then
        RetryStartTotal()
    end
end)

ns.Listen("COMBAT_ENDED", RetryStartTotal)

-- The calendar was read: matches waiting for it are checked.
ns.Listen("CALENDAR_READY", function()
    M.ResolveCtaChecks()
end)

-- The queue may be seen entering a little after the match started.
ns.Listen("QUEUE_ENTERED", function()
    local match = Pending()
    if match and not match.queue and match.enteredAt and time() - match.enteredAt < 180 then
        match.queue = ns.Queue.TakeEntered(match.key)
    end
end)
