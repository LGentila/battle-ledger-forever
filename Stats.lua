-- Battle Ledger Forever: calculations (no interface here, so they can be tested).
--
-- Priority of the sources of a value (points, queue time, duration, honor):
--   your measure > community value (share codes) > built-in starting value
--   > forum estimate. Tooltips always say where a value comes from.
--
-- Points of a win and of a loss: median of the last 3 usable measures, per
-- battleground and Call to Arms state, for the whole account (the points do
-- not depend on the character, until proven otherwise).
--
-- Smoothed win rate: p = (wins + 1) / (matches + 2), 50% without data. The
-- character's own rate if it has 10 matches or more in this battleground,
-- else the account's rate for the same faction.
--
-- Expected points of a match: E = p * W + (1 - p) * L.
-- Time of a cycle: median queue time (same faction) + time spent in the
-- battleground (from entering to leaving).
-- Points per hour: E / cycle. Honor per hour: the same with the average honor
-- of a win and of a loss. At the weekly cap, points per hour are 0 and the
-- best battleground is chosen by honor per hour.
-- Matches for the next rank: ceil(left / W) wins or ceil(left / L) losses.
-- Estimated matches: ceil(left / E). Estimated hours: matches * cycle.
-- Best battleground: the most points per hour among those the character can
-- enter; on a tie, Rank Points Forever's order (IsBetter).

local _, ns = ...

local S = {}
ns.Stats = S

local MAX_SAMPLES = 3       -- measures used for the median
local OWN_RATE_MIN = 10     -- matches a character needs for its own win rate
local WEEK = 7 * 86400

S.gen = 0
local cache = {}

-- Statistics are computed on demand and kept until the next recorded match.
function S.Invalidate()
    S.gen = S.gen + 1
    cache = {}
end

local function Cached(key, fn)
    local value = cache[key]
    if value == nil then
        value = fn()
        cache[key] = value
    end
    return value
end

---------------------------------------------------------------------------
-- Measures of rank points
---------------------------------------------------------------------------
-- A match tells what a battleground gives for a result when it was won or
-- lost, the cap didn't cut the points, no new season started, and the Call
-- to Arms is known for sure.
function S.IsLearnable(m)
    return (m.result == "win" or m.result == "loss") and not m.capped and not m.seasonReset and not m.ctaCheck
        and type(m.gain) == "number" and m.gain >= 0 and m.key ~= nil
end

local function SlotName(result, cta)
    return result .. (cta and "H" or "")
end

-- Last measures per battleground, result and Call to Arms (since "forget").
function S.Measures()
    return Cached("measures", function()
        local m = { slots = {}, counts = {} }
        local db = ns.db
        local from = db.measuresFrom or 0
        for i = #db.matches, 1, -1 do
            local match = db.matches[i]
            if (match.time or 0) >= from and S.IsLearnable(match) then
                local slot = SlotName(match.result, match.cta)
                local slots = m.slots[match.key] or {}
                m.slots[match.key] = slots
                local samples = slots[slot] or {}
                slots[slot] = samples
                if #samples < MAX_SAMPLES then
                    table.insert(samples, match.gain)
                end
                local counts = m.counts[match.key] or {}
                m.counts[match.key] = counts
                counts[slot] = (counts[slot] or 0) + 1
            end
        end
        return m
    end)
end

-- "Forget the measures" (/blf forget, as /rpf forget): the tables start
-- again from the estimates. Nothing is deleted from the history.
function S.Forget()
    ns.db.measuresFrom = time()
    S.Invalidate()
    ns.Log("stats", "measures forgotten")
    ns.Fire("MATCHES_CHANGED")
end

function S.UseCommunity()
    return ns.db.settings.data.useCommunity and true or false
end

-- Points of a result: value, source ("measured", "community", "default",
-- "forum"), number of measures, and a detail (label key or contributors).
function S.Points(key, name, result, cta)
    local measures = S.Measures()
    local slot = SlotName(result, cta)
    local samples = key and measures.slots[key] and measures.slots[key][slot]
    if samples and #samples > 0 then
        return ns.Median(samples), "measured", measures.counts[key][slot]
    end
    if S.UseCommunity() and ns.Share then
        local value, count, contributors = ns.Share.CommunityValue(key, cta and "pointsCta" or "points", result)
        if value then
            return value, "community", count, contributors
        end
    end
    local value, source, count = ns.D.Points(key, name, result, cta)
    if source == "forum" then
        return value, "forum", 0, source
    end
    return value, "default", count, source
end

---------------------------------------------------------------------------
-- Queue times, durations, honor
---------------------------------------------------------------------------
local function QueueSamples()
    return Cached("queueSamples", function()
        local byKey, byKeyFaction = {}, {}
        for _, q in ipairs(ns.db.queues) do
            local tag = tonumber(q.tag)
            if q.key and tag and tag >= 0 and tag <= 7200 then
                byKey[q.key] = byKey[q.key] or {}
                table.insert(byKey[q.key], tag)
                if q.faction then
                    local id = q.key .. "|" .. q.faction
                    byKeyFaction[id] = byKeyFaction[id] or {}
                    table.insert(byKeyFaction[id], tag)
                end
            end
        end
        return { byKey = byKey, byKeyFaction = byKeyFaction }
    end)
end

-- Median queue time: value (seconds), source, count.
function S.QueueTime(key, faction)
    local samples = QueueSamples()
    local list = faction and samples.byKeyFaction[(key or "") .. "|" .. faction]
    if not faction then
        list = samples.byKey[key or ""]
    end
    if list and #list > 0 then
        return ns.Median(list), "measured", #list
    end
    if S.UseCommunity() and ns.Share then
        local value, count, contributors = ns.Share.CommunityValue(key, "tag", faction)
        if value then
            return value, "community", count, contributors
        end
    end
    return ns.D.QUEUE_TIME, "estimate", 0
end

local function MatchAverages()
    return Cached("matchAverages", function()
        local by = {}
        for _, m in ipairs(ns.db.matches) do
            local key = m.key
            if key then
                local a = by[key]
                if not a then
                    a = { durSum = 0, durN = 0, staySum = 0, stayN = 0, inSum = 0, inN = 0,
                        honor = { win = { 0, 0 }, loss = { 0, 0 } } }
                    by[key] = a
                end
                if type(m.duration) == "number" and m.duration > 0 then
                    a.durSum, a.durN = a.durSum + m.duration, a.durN + 1
                end
                if type(m.stay) == "number" and m.stay > 0 and m.result ~= "left" then
                    a.staySum, a.stayN = a.staySum + m.stay, a.stayN + 1
                end
                if type(m.inBG) == "number" and m.inBG > 0 and m.result ~= "left" then
                    a.inSum, a.inN = a.inSum + m.inBG, a.inN + 1
                end
                local h = a.honor[m.result]
                if h and type(m.honor) == "number" then
                    h[1], h[2] = h[1] + m.honor, h[2] + 1
                end
            end
        end
        return by
    end)
end

-- A built-in value of the battleground: value, "default", count, source
-- key; nil when there is none.
local function BuiltIn(key, field, result)
    local value, source, count = ns.D.Value(key, key and ns.BG.Name(key), field, result)
    if value then
        return value, "default", count, source
    end
    return nil
end

-- Average match duration (as the game reports it): value, source, count.
function S.Duration(key)
    local a = MatchAverages()[key or ""]
    if a and a.durN > 0 then
        return a.durSum / a.durN, "measured", a.durN
    end
    if S.UseCommunity() and ns.Share then
        local value, count, contributors = ns.Share.CommunityValue(key, "duration")
        if value then
            return value, "community", count, contributors
        end
    end
    local value, source, count, detail = BuiltIn(key, "duration")
    if value then
        return value, source, count, detail
    end
    return ns.D.MATCH_DURATION, "estimate", 0
end

-- Time spent in the battleground per match, from entering to leaving.
function S.TimeInBattleground(key)
    local a = MatchAverages()[key or ""]
    if a and a.stayN > 0 then
        return a.staySum / a.stayN, "measured", a.stayN
    end
    if a and a.inN > 0 then
        return a.inSum / a.inN + ns.D.SCOREBOARD_TIME, "measured", a.inN
    end
    local duration, source, count, detail = S.Duration(key)
    if source == "default" or source == "estimate" then
        -- Built-in: the time from entering to the end, when it is known.
        local inBG, inSource, inCount, inDetail = BuiltIn(key, "inBG")
        if inBG then
            return inBG + ns.D.SCOREBOARD_TIME, inSource, inCount, inDetail
        end
    end
    return duration + ns.D.SCOREBOARD_TIME, source, count, detail
end

-- Average honor of a result: value, source, count.
function S.Honor(key, result)
    local a = MatchAverages()[key or ""]
    local h = a and a.honor[result]
    if h and h[2] > 0 then
        return h[1] / h[2], "measured", h[2]
    end
    if S.UseCommunity() and ns.Share then
        local value, count, contributors = ns.Share.CommunityValue(key, "honor", result)
        if value then
            return value, "community", count, contributors
        end
    end
    local value, source, count, detail = BuiltIn(key, "honor", result)
    if value then
        return value, source, count, detail
    end
    return ns.D.HONOR[result] or 0, "estimate", 0
end

---------------------------------------------------------------------------
-- Win rates
---------------------------------------------------------------------------
local function WinCounts()
    return Cached("winCounts", function()
        local byChar, byFaction, byKey = {}, {}, {}
        local function add(t, id, win)
            local c = t[id]
            if not c then
                c = { wins = 0, n = 0 }
                t[id] = c
            end
            c.n = c.n + 1
            if win then
                c.wins = c.wins + 1
            end
        end
        for _, m in ipairs(ns.db.matches) do
            if m.key and (m.result == "win" or m.result == "loss") then
                local win = m.result == "win"
                if m.char then
                    add(byChar, m.char .. "|" .. m.key, win)
                end
                if m.faction then
                    add(byFaction, m.faction .. "|" .. m.key, win)
                end
                add(byKey, m.key, win)
            end
        end
        return { byChar = byChar, byFaction = byFaction, byKey = byKey }
    end)
end

function S.Smoothed(wins, n)
    return (wins + 1) / (n + 2)
end

-- Smoothed win rate: p, wins, matches, scope ("character", "faction", "account").
function S.WinRate(key, faction, charKey)
    local counts = WinCounts()
    local own = charKey and counts.byChar[charKey .. "|" .. (key or "")]
    if own and own.n >= OWN_RATE_MIN then
        return S.Smoothed(own.wins, own.n), own.wins, own.n, "character"
    end
    local c
    if faction then
        c = counts.byFaction[faction .. "|" .. (key or "")]
        if c then
            return S.Smoothed(c.wins, c.n), c.wins, c.n, "faction"
        end
        return 0.5, 0, 0, "faction"
    end
    c = counts.byKey[key or ""]
    if c then
        return S.Smoothed(c.wins, c.n), c.wins, c.n, "account"
    end
    return 0.5, 0, 0, "account"
end

---------------------------------------------------------------------------
-- Ranks: one row per battleground
---------------------------------------------------------------------------
function S.MatchesNeeded(remaining, gain)
    if not (remaining and gain) or gain <= 0 or remaining <= 0 then
        return nil
    end
    return math.max(1, math.ceil(remaining / gain))
end

-- A rank up guaranteed in one match (even a loss is enough) comes first,
-- then the most points for a win and a loss together, then Call to Arms.
function S.IsBetter(a, b)
    local aSure, bSure = a.lossesNeeded == 1, b.lossesNeeded == 1
    if aSure ~= bSure then
        return aSure
    end
    local aPoints, bPoints = (a.win or 0) + (a.loss or 0), (b.win or 0) + (b.loss or 0)
    if aPoints ~= bPoints then
        return aPoints > bPoints
    end
    return (a.isHoliday and true or false) and not b.isHoliday
end

local function Better(a, b, capped)
    local va = capped and (a.hph or 0) or (a.pph or 0)
    local vb = capped and (b.hph or 0) or (b.pph or 0)
    if math.abs(va - vb) > 1e-6 then
        return va > vb
    end
    return S.IsBetter(a, b)
end

-- The best battleground among those the character can enter, and the set
-- of those as good as it (all shown in green, as in Rank Points Forever).
-- nil when they are all worth the same.
function S.PickBest(rows, capped)
    local best
    for _, row in ipairs(rows) do
        if row.canEnter and (not best or Better(row, best, capped)) then
            best = row
        end
    end
    if not best then
        return nil
    end
    local set, worseFound = {}, false
    for _, row in ipairs(rows) do
        if row.canEnter then
            if Better(best, row, capped) then
                worseFound = true
            else
                set[row] = true
            end
        end
    end
    if not worseFound then
        return nil
    end
    return best, set
end

-- Everything the Summary tab and the PvP window button show.
function S.RankView()
    local v = {}
    local s, hidden = ns.Rank.GetState()
    v.state, v.hidden = s, hidden
    local _, all = ns.BG.List()
    v.holiday, v.holidaySource = ns.BG.GetHoliday(all)
    v.capped = s and s.capped and not s.isMax or false
    local remaining = s and not s.isMax and s.remaining
    if remaining and remaining <= 0 then
        remaining = nil
    end
    v.remaining = remaining
    v.weekLeft = s and not s.isMax and s.weekLeft
    local faction = ns.PlayerFaction()
    v.rows = {}
    for _, bg in ipairs(all) do
        local row = {
            key = bg.key, name = bg.name, canEnter = bg.canEnter, seed = bg.seed,
            isHoliday = v.holiday ~= nil and (v.holiday.key == bg.key),
        }
        row.win, row.winSrc, row.winN, row.winDetail = S.Points(bg.key, bg.name, "win", row.isHoliday)
        row.loss, row.lossSrc, row.lossN, row.lossDetail = S.Points(bg.key, bg.name, "loss", row.isHoliday)
        row.winsNeeded = S.MatchesNeeded(remaining, row.win)
        row.lossesNeeded = S.MatchesNeeded(remaining, row.loss)
        row.p, row.pWins, row.pN, row.pScope = S.WinRate(bg.key, faction, ns.charKey)
        row.expected = row.p * row.win + (1 - row.p) * row.loss
        row.queue, row.queueSrc, row.queueN = S.QueueTime(bg.key, faction)
        row.stay, row.staySrc, row.stayN = S.TimeInBattleground(bg.key)
        row.cycle = math.max(row.queue + row.stay, 60)
        row.pph = v.capped and 0 or row.expected * 3600 / row.cycle
        row.honorWin, row.honorWinSrc = S.Honor(bg.key, "win")
        row.honorLoss, row.honorLossSrc = S.Honor(bg.key, "loss")
        row.expectedHonor = row.p * row.honorWin + (1 - row.p) * row.honorLoss
        row.hph = row.expectedHonor * 3600 / row.cycle
        row.matchesNeeded = S.MatchesNeeded(remaining, row.expected)
        row.hoursNeeded = row.matchesNeeded and row.matchesNeeded * row.cycle / 3600
        if v.weekLeft and v.weekLeft > 0 then
            row.capWins = S.MatchesNeeded(v.weekLeft, row.win)
            row.capMatches = S.MatchesNeeded(v.weekLeft, row.expected)
            row.capHours = row.capMatches and row.capMatches * row.cycle / 3600
        end
        table.insert(v.rows, row)
    end
    v.best, v.bestSet = S.PickBest(v.rows, v.capped)
    v.bestSet = v.bestSet or {}
    return v
end

---------------------------------------------------------------------------
-- Filters (Statistics tab)
---------------------------------------------------------------------------
-- filters: char ("current"/"all"), period ("week"/"lastweek"/"season"/"all"),
-- faction ("current"/"all"), cta ("all"/"only"/"without"), bg ("all"/key),
-- tagFaction (a faction: only its queue times count, as they depend a lot on
-- the faction).
function S.MakeFilter(filters)
    filters = filters or {}
    local charKey = filters.char == "current" and ns.charKey or nil
    local faction = filters.faction == "current" and ns.PlayerFaction() or nil
    local weekKey = ns.WeekKey()
    local season = ns.CurrentSeason()
    local from, to
    if filters.period == "week" then
        if weekKey then
            from, to = weekKey - WEEK, weekKey
        else
            from, to = time() - WEEK, math.huge
        end
    elseif filters.period == "lastweek" then
        if weekKey then
            from, to = weekKey - 2 * WEEK, weekKey - WEEK
        else
            from, to = time() - 2 * WEEK, time() - WEEK
        end
    end
    local seasonOnly = filters.period == "season" and season
    local cta = filters.cta
    local bg = filters.bg ~= "all" and filters.bg or nil
    return function(m, t)
        t = t or m.time or 0
        if charKey and m.char ~= charKey then
            return false
        end
        if faction and m.faction ~= faction then
            return false
        end
        if from and (t < from or t >= to) then
            return false
        end
        if seasonOnly and m.season ~= season then
            return false
        end
        if cta == "only" and not m.cta then
            return false
        elseif cta == "without" and m.cta then
            return false
        end
        if bg and m.key ~= bg then
            return false
        end
        return true
    end
end

local function FilterSignature(filters)
    filters = filters or {}
    return table.concat({ filters.char or "", filters.period or "", filters.faction or "", filters.cta or "",
        filters.bg or "", filters.tagFaction or "", ns.charKey or "" }, "|")
end

local function NewAggregate()
    return {
        matches = 0, wins = 0, losses = 0, draws = 0, left = 0, unknown = 0,
        tags = {}, durSum = 0, durN = 0,
        honorSum = 0, honorN = 0, honorWinSum = 0, honorWinN = 0, honorLossSum = 0, honorLossN = 0,
        hkSum = 0, hkN = 0, kbSum = 0, kbN = 0, deathsSum = 0, deathsN = 0,
        damageSum = 0, damageN = 0, healingSum = 0, healingN = 0, pointsSum = 0,
        streak = nil, streakType = nil, bestWin = 0, bestLoss = 0, records = {},
    }
end

local function Record(agg, name, value, m, lower)
    local r = agg.records[name]
    if value and (not r or (lower and value < r.value) or (not lower and value > r.value)) then
        agg.records[name] = { value = value, match = m }
    end
end

local function AddToAggregate(agg, m)
    agg.matches = agg.matches + 1
    local result = m.result
    if result == "win" then
        agg.wins = agg.wins + 1
    elseif result == "loss" then
        agg.losses = agg.losses + 1
    elseif result == "draw" then
        agg.draws = agg.draws + 1
    elseif result == "left" then
        agg.left = agg.left + 1
    else
        agg.unknown = agg.unknown + 1
    end
    if result == "win" or result == "loss" then
        if agg.streakType == result then
            agg.streak = agg.streak + 1
        else
            agg.streakType, agg.streak = result, 1
        end
        if result == "win" and agg.streak > agg.bestWin then
            agg.bestWin = agg.streak
        elseif result == "loss" and agg.streak > agg.bestLoss then
            agg.bestLoss = agg.streak
        end
    end
    if type(m.duration) == "number" and m.duration > 0 then
        agg.durSum, agg.durN = agg.durSum + m.duration, agg.durN + 1
        Record(agg, "longest", m.duration, m)
        if result == "win" then
            Record(agg, "fastest", m.duration, m, true)
        end
    end
    if type(m.honor) == "number" then
        agg.honorSum, agg.honorN = agg.honorSum + m.honor, agg.honorN + 1
        if result == "win" then
            agg.honorWinSum, agg.honorWinN = agg.honorWinSum + m.honor, agg.honorWinN + 1
        elseif result == "loss" then
            agg.honorLossSum, agg.honorLossN = agg.honorLossSum + m.honor, agg.honorLossN + 1
        end
        Record(agg, "honor", m.honor, m)
    end
    local hk = tonumber(m.hkScore or m.hk)
    if hk then
        agg.hkSum, agg.hkN = agg.hkSum + hk, agg.hkN + 1
        Record(agg, "hk", hk, m)
    end
    if type(m.kb) == "number" then
        agg.kbSum, agg.kbN = agg.kbSum + m.kb, agg.kbN + 1
        Record(agg, "kb", m.kb, m)
    end
    if type(m.deaths) == "number" then
        agg.deathsSum, agg.deathsN = agg.deathsSum + m.deaths, agg.deathsN + 1
    end
    if type(m.damage) == "number" then
        agg.damageSum, agg.damageN = agg.damageSum + m.damage, agg.damageN + 1
    end
    if type(m.healing) == "number" then
        agg.healingSum, agg.healingN = agg.healingSum + m.healing, agg.healingN + 1
    end
    if type(m.gain) == "number" then
        agg.pointsSum = agg.pointsSum + m.gain
    end
end

-- Averages and rates of an aggregate, ready to show.
function S.Finish(agg)
    local function avg(sum, n)
        return n > 0 and sum / n or nil
    end
    agg.winRate = (agg.wins + agg.losses) > 0 and agg.wins / (agg.wins + agg.losses) or nil
    agg.tagMean = ns.Mean(agg.tags)
    agg.tagMedian = ns.Median(agg.tags)
    agg.tagN = #agg.tags
    agg.duration = avg(agg.durSum, agg.durN)
    agg.honor = avg(agg.honorSum, agg.honorN)
    agg.honorWin = avg(agg.honorWinSum, agg.honorWinN)
    agg.honorLoss = avg(agg.honorLossSum, agg.honorLossN)
    agg.hk = avg(agg.hkSum, agg.hkN)
    agg.kb = avg(agg.kbSum, agg.kbN)
    agg.deaths = avg(agg.deathsSum, agg.deathsN)
    agg.damage = avg(agg.damageSum, agg.damageN)
    agg.healing = avg(agg.healingSum, agg.healingN)
    return agg
end

-- Statistics per battleground for the Statistics tab, with the filters.
-- Returns { keys = { key, ... }, byKey = { [key] = aggregate }, total = aggregate }.
function S.BattlegroundStats(filters)
    return Cached("bg:" .. FilterSignature(filters), function()
        local keep = S.MakeFilter(filters)
        local tagFaction = filters and filters.tagFaction
        local out = { keys = {}, byKey = {}, total = NewAggregate() }
        local _, all = ns.BG.List()
        for _, bg in ipairs(all) do
            if not out.byKey[bg.key] then
                out.byKey[bg.key] = NewAggregate()
                table.insert(out.keys, bg.key)
            end
        end
        for _, m in ipairs(ns.db.matches) do
            if m.key and keep(m) then
                local agg = out.byKey[m.key]
                if not agg then
                    agg = NewAggregate()
                    out.byKey[m.key] = agg
                    table.insert(out.keys, m.key)
                end
                AddToAggregate(agg, m)
                AddToAggregate(out.total, m)
            end
        end
        -- Queue times: every invitation counts, expired ones too.
        for _, q in ipairs(ns.db.queues) do
            local tag = tonumber(q.tag)
            if q.key and tag and (not tagFaction or q.faction == tagFaction)
                and keep(q, q.popAt or q.ended or q.queuedAt) then
                local agg = out.byKey[q.key]
                if agg then
                    table.insert(agg.tags, tag)
                    table.insert(out.total.tags, tag)
                end
            end
        end
        for _, agg in pairs(out.byKey) do
            S.Finish(agg)
        end
        S.Finish(out.total)
        return out
    end)
end

---------------------------------------------------------------------------
-- Today, session, last match
---------------------------------------------------------------------------
local function Summarize(test)
    local s = { matches = 0, wins = 0, losses = 0, points = 0, honor = 0, hk = 0 }
    local matches = ns.db.matches
    for i = #matches, 1, -1 do
        local m = matches[i]
        local include, stop = test(m)
        if stop then
            break
        end
        if include then
            s.matches = s.matches + 1
            if m.result == "win" then
                s.wins = s.wins + 1
            elseif m.result == "loss" then
                s.losses = s.losses + 1
            end
            s.points = s.points + (tonumber(m.gain) or 0)
            s.honor = s.honor + (tonumber(m.honor) or 0)
            s.hk = s.hk + (tonumber(m.hk or m.hkScore) or 0)
        end
    end
    return s
end

-- Matches of today (game day) for the current character.
function S.Today()
    local day, key = ns.GetDayKey(0), ns.charKey
    return Summarize(function(m)
        return m.char == key and m.day == day, m.day ~= nil and m.day < day
    end)
end

-- The same matches, oldest first, for the tooltip of the Summary tab.
function S.TodayMatches()
    local day, key = ns.GetDayKey(0), ns.charKey
    local list = {}
    local matches = ns.db.matches
    for i = #matches, 1, -1 do
        local m = matches[i]
        if m.day ~= nil and m.day < day then
            break
        end
        if m.char == key and m.day == day then
            table.insert(list, 1, m)
        end
    end
    return list
end

-- Matches of the session (since login, not since a /reload).
function S.Session()
    local entry = ns.Char()
    local session = entry and entry.session
    local start = session and session.start or time()
    local key = ns.charKey
    local s = Summarize(function(m)
        return m.char == key and (m.time or 0) >= start, (m.time or 0) < start - 86400
    end)
    s.start = start
    local today = ns.Kills.Today()
    if session and session.kills and today and session.day == ns.GetDayKey(0) and today >= session.kills then
        s.kills = today - session.kills
    end
    return s
end

---------------------------------------------------------------------------
-- Characters tab
---------------------------------------------------------------------------
local CHARACTER_SORTS = {
    name = function(r) return r.name:lower() end,
    level = function(r) return r.level or 0 end,
    faction = function(r) return r.faction or "" end,
    rank = function(r) return (r.rank or -1) * 100000 + (r.total or 0) end,
    total = function(r) return r.total or -1 end,
    cap = function(r) return r.capLeft or (r.capReached and -1) or 1e9 end,
    kills = function(r) return r.kills or -1 end,
    week = function(r) return r.weekMatches or 0 end,
    seen = function(r) return r.lastSeen or 0 end,
}
S.CHARACTER_SORTS = CHARACTER_SORTS

function S.CharacterRows(showIgnored, sortKey, desc)
    local db = ns.db
    local weekKey = ns.WeekKey()
    local capTotal = ns.Rank.CurrentCapTotal()
    local weekMatches, rpfMatches = {}, {}
    local weekStart = weekKey and weekKey - WEEK
    for _, m in ipairs(db.matches) do
        if m.char then
            if weekStart and (m.time or 0) >= weekStart then
                weekMatches[m.char] = (weekMatches[m.char] or 0) + 1
            end
            if m.char:match("^rpf:") then
                rpfMatches[m.char] = (rpfMatches[m.char] or 0) + 1
            end
        end
    end
    local rows, ignoredCount = {}, 0
    for key, entry in pairs(db.characters) do
        if type(entry) == "table" then
            if entry.ignored then
                ignoredCount = ignoredCount + 1
            end
            if showIgnored or not entry.ignored then
                local r = {
                    key = key, name = key, class = entry.class, level = entry.level, faction = entry.faction,
                    kills = tonumber(entry.kills), lastSeen = entry.lastSeen, ignored = entry.ignored,
                    isCurrent = key == ns.charKey, weekMatches = weekMatches[key] or 0,
                }
                local rank = type(entry.rank) == "table" and entry.rank or nil
                if rank then
                    r.rank, r.total = rank.rank, rank.total
                    if rank.weekKey and weekKey and rank.weekKey == weekKey then
                        if rank.capTotal and rank.total then
                            r.capLeft = math.max(rank.capTotal - rank.total, 0)
                        end
                    elseif rank.total then
                        r.notThisWeek = true
                        if capTotal then
                            r.capLeft = math.max(capTotal - rank.total, 0)
                        end
                    end
                    if r.capLeft == 0 then
                        r.capReached, r.capLeft = true, nil
                    end
                end
                table.insert(rows, r)
            end
        end
    end
    -- Matches imported from Rank Points Forever whose character is not known yet.
    for key, count in pairs(rpfMatches) do
        table.insert(rows, {
            key = key, name = ns.CharacterName(key), pseudo = true, rpfMatches = count,
            weekMatches = weekMatches[key] or 0,
        })
    end
    local sortFn = CHARACTER_SORTS[sortKey or "rank"] or CHARACTER_SORTS.rank
    table.sort(rows, function(a, b)
        if (a.pseudo and true or false) ~= (b.pseudo and true or false) then
            return not a.pseudo
        end
        local va, vb = sortFn(a), sortFn(b)
        if va ~= vb then
            if desc then
                return va > vb
            end
            return va < vb
        end
        return a.key < b.key
    end)
    return rows, ignoredCount
end
