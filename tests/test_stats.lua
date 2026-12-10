-- Calculations of section 6 on known data sets.
local T, H = ...

local NOW = H.Mock.DEFAULT_NOW
local WEEK = 7 * 86400

-- A world where the saved data holds the given matches and queues.
local function WithData(matches, queues, opts)
    local w = H.World(opts)
    w.saved.BattleLedgerForeverDB = { version = 1, matches = matches or {}, queues = queues or {} }
    w:Login()
    w:Advance(5)
    return w
end

local function Row(view, key)
    for _, row in ipairs(view.rows) do
        if row.key == key then
            return row
        end
    end
end

T.test("only clean wins and losses are measures", function()
    local S = H.LoggedIn().ns.Stats
    T.ok(S.IsLearnable(H.Match({ result = "win", gain = 100 })))
    T.ok(S.IsLearnable(H.Match({ result = "loss", gain = 0 })))
    for _, fields in ipairs({
        { result = "left", gain = 0 }, { result = "draw", gain = 50 }, { result = "unknown", gain = 100 },
        { result = "win", gain = 100, capped = true }, { result = "win", seasonReset = true, gain = false },
        { result = "win", gain = 100, ctaCheck = true }, { result = "win", gain = -10 },
    }) do
        local m = H.Match(fields)
        if m.gain == false then
            m.gain = nil
        end
        T.no(S.IsLearnable(m), "not a measure: " .. tostring(fields.result))
    end
end)

T.test("points: median of the last 3 measures, per battleground and Call to Arms", function()
    local w = WithData({
        H.Match({ time = NOW - 900, result = "win", gain = 100 }),
        H.Match({ time = NOW - 800, result = "win", gain = 120 }),
        H.Match({ time = NOW - 700, result = "loss", gain = 20 }),
        H.Match({ time = NOW - 600, result = "win", gain = 90 }),
        H.Match({ time = NOW - 500, result = "win", gain = 300, capped = true }),
        H.Match({ time = NOW - 400, result = "left", gain = 0 }),
        H.Match({ time = NOW - 300, result = "win", gain = 110 }),
        H.Match({ time = NOW - 200, result = "loss", gain = 30, cta = true }),
        H.Match({ time = NOW - 100, result = "draw", gain = 40 }),
        H.Match({ time = NOW - 50, key = "529", result = "win", gain = 75 }),
    })
    local S = w.ns.Stats
    local value, source, count = S.Points("489", "Warsong Gulch", "win", false)
    T.eq(value, 110, "median of 110, 90 and 120")
    T.eq(source, "measured")
    T.eq(count, 4)
    T.eq(S.Points("489", "Warsong Gulch", "loss", false), 20)
    T.eq(S.Points("489", "Warsong Gulch", "loss", true), 30)
    local v, src, n, detail = S.Points("489", "Warsong Gulch", "win", true)
    T.eq(v, 150, "built-in value of the Call to Arms win")
    T.eq(src, "default")
    T.eq(n, 7, "matches behind the built-in value")
    T.eq(detail, "rpf2612")
    v, src = S.Points("2997", "Darkspear Islands", "loss", false)
    T.eq(v, 25)
    T.eq(src, "forum", "never measured outside its Call to Arms")
    v, src, n = S.Points("2997", "Darkspear Islands", "win", true)
    T.eq(v, 150)
    T.eq(src, "default")
    T.eq(n, 4)
    v, src, n = S.Points("30", "Alterac Valley", "win", false)
    T.eq(v, 0, "Alterac Valley: 0 point in 27 matches")
    T.eq(src, "default")
    T.eq(n, 14)
    v, src = S.Points("30", "Alterac Valley", "win", true)
    T.eq(v, 150)
    T.eq(src, "forum", "never measured during its Call to Arms")
    v, src = S.Points("2900", "\195\142les des Sombrelances", "win", true)
    T.eq(v, 150, "found by its French name too")
    T.eq(src, "default")
    T.eq(S.Points("529", "Arathi Basin", "win", false), 75, "each battleground on its own")
end)

T.test("forgetting the measures goes back to the estimates", function()
    local w = WithData({ H.Match({ time = NOW - 100, result = "win", gain = 130 }) })
    local S = w.ns.Stats
    T.eq(S.Points("489", "Warsong Gulch", "win", false), 130)
    w.ns.db.measuresFrom = NOW
    S.Invalidate()
    T.eq(select(2, S.Points("489", "Warsong Gulch", "win", false)), "forum")
    T.eq(#w.ns.db.matches, 1, "nothing deleted")
end)

T.test("smoothed win rate: the character's from 10 matches, else the faction's", function()
    local matches = {}
    for i = 1, 6 do
        table.insert(matches, H.Match({ result = i <= 4 and "win" or "loss" }))
    end
    table.insert(matches, H.Match({ char = "Brisa Vale", result = "loss" }))
    table.insert(matches, H.Match({ char = "Corvin Ashdown", result = "win", faction = "Horde" }))
    local w = WithData(matches)
    local S = w.ns.Stats
    local p, wins, n, scope = S.WinRate("489", "Alliance", "Testchar Brightwood")
    T.near(p, (4 + 1) / (7 + 2))
    T.eq(wins, 4)
    T.eq(n, 7)
    T.eq(scope, "faction")
    local _
    p, _, _, scope = S.WinRate("529", "Alliance", "Testchar Brightwood")
    T.eq(p, 0.5, "no data: 50%")
    T.eq(scope, "faction")
    for _ = 1, 4 do
        table.insert(w.ns.db.matches, H.Match({ result = "win" }))
    end
    S.Invalidate()
    p, _, n, scope = S.WinRate("489", "Alliance", "Testchar Brightwood")
    T.eq(scope, "character")
    T.eq(n, 10)
    T.near(p, (8 + 1) / (10 + 2))
    T.near(S.Smoothed(0, 0), 0.5)
end)

T.test("queue time: median of the same faction", function()
    local w = WithData({}, {
        { key = "489", faction = "Alliance", tag = 100 }, { key = "489", faction = "Alliance", tag = 300 },
        { key = "489", faction = "Alliance", tag = 200 }, { key = "489", faction = "Horde", tag = 900 },
        { key = "489", faction = "Alliance", tag = 99999 }, -- impossible: ignored
    })
    local S = w.ns.Stats
    local value, source, count = S.QueueTime("489", "Alliance")
    T.eq(value, 200)
    T.eq(source, "measured")
    T.eq(count, 3)
    T.eq(S.QueueTime("489", "Horde"), 900)
    value, source = S.QueueTime("529", "Alliance")
    T.eq(value, 300)
    T.eq(source, "estimate")
end)

T.test("points per hour, matches and hours for the next rank, best battleground", function()
    local w = WithData({
        H.Match({ result = "win", gain = 100, stay = 1000, honor = nil }),
        H.Match({ result = "win", gain = 100, stay = 1000 }),
        H.Match({ result = "loss", gain = 20, stay = 1300 }),
    }, {
        { key = "489", faction = "Alliance", tag = 100 }, { key = "489", faction = "Alliance", tag = 200 },
        { key = "489", faction = "Alliance", tag = 300 },
    })
    local v = w.ns.Stats.RankView()
    T.eq(v.remaining, 700)
    T.eq(v.weekLeft, 4750)
    local wsg = Row(v, "489")
    T.eq(wsg.win, 100)
    T.eq(wsg.loss, 20)
    T.near(wsg.p, 0.6)
    T.near(wsg.expected, 68)
    T.eq(wsg.queue, 200)
    T.near(wsg.stay, 1100)
    T.near(wsg.cycle, 1300)
    T.near(wsg.pph, 68 * 3600 / 1300)
    T.eq(wsg.winsNeeded, 7)
    T.eq(wsg.lossesNeeded, 35)
    T.eq(wsg.matchesNeeded, 11)
    T.near(wsg.hoursNeeded, 11 * 1300 / 3600)
    T.eq(wsg.capWins, 48)
    T.eq(wsg.capMatches, 70)
    T.near(wsg.honorWin, 214, nil, "built-in honor of Warsong Gulch")
    T.near(wsg.hph, (0.6 * 214 + 0.4 * 50) * 3600 / 1300)
    local ab = Row(v, "529")
    T.near(ab.expected, 62.5)
    T.near(ab.cycle, 300 + 1487 + 45, nil, "built-in time in Arathi Basin")
    T.near(ab.pph, 62.5 * 3600 / 1832)
    T.eq(v.best, wsg)
    T.ok(v.bestSet[wsg])
    T.no(v.bestSet[ab])
    T.no(Row(v, "30").canEnter, "Alterac Valley shown, not chosen")
end)

T.test("no match yet: built-in values, the shortest battleground first", function()
    local w = WithData({})
    local S = w.ns.Stats
    local v = S.RankView()
    T.eq(#v.rows, 4)
    for _, row in ipairs(v.rows) do
        T.ok(row.win and row.loss and row.pph, "values from the start for " .. row.name)
        T.ok(row.win == 0 or row.winsNeeded, "wins needed for " .. row.name)
    end
    T.eq(Row(v, "30").winsNeeded, nil, "0 point a match: no number of wins (a dash)")
    -- Same points everywhere (forum estimates), but a Warsong Gulch match is
    -- the shortest of the built-in times.
    local wsg = Row(v, "489")
    T.near(wsg.stay, 909 + 45)
    T.eq(select(2, S.TimeInBattleground("489")), "default")
    T.eq(select(3, S.TimeInBattleground("489")), 13)
    T.near(Row(v, "2997").stay, 997 + 45)
    T.eq(v.best, wsg)
    T.eq(Row(v, "30").win, 0, "Alterac Valley: built-in 0 point")
    local value, source, count, detail = S.Duration("30")
    T.eq(value, 847)
    T.eq(source, "default")
    T.eq(count, 27)
    T.eq(detail, "rpf2612")
    T.eq(S.Honor("2997", "win"), 930)
    T.eq(select(2, S.Duration("name:Eye of the Storm")), "estimate", "no built-in value: cautious estimate")
    T.eq(S.Duration("name:Eye of the Storm"), 1200)
    T.eq(S.Honor("name:Eye of the Storm", "loss"), 240)
end)

T.test("battlegrounds worth the same: no best one", function()
    local S = H.LoggedIn().ns.Stats
    local function Same()
        return { canEnter = true, pph = 100, win = 100, loss = 25, lossesNeeded = 4 }
    end
    T.eq(S.PickBest({ Same(), Same(), Same() }, false), nil)
end)

T.test("Call to Arms battleground: its points and the best pick", function()
    local w = H.World()
    w:AddCalendarHoliday("Call to Arms: Arathi Basin", "2026-12-04", "2026-12-09")
    w:Login()
    w:Advance(5)
    local v = w.ns.Stats.RankView()
    local ab = Row(v, "529")
    T.ok(ab.isHoliday)
    T.eq(ab.win, 150)
    T.eq(ab.loss, 35)
    T.eq(v.best, ab)
end)

T.test("weekly cap reached: no points per hour, best by honor per hour", function()
    local w = H.World()
    w.state.rank.total = 6750
    w.saved.BattleLedgerForeverDB = { version = 1, matches = {
        H.Match({ key = "2997", result = "win", gain = 100, honor = 900 }),
        H.Match({ key = "2997", result = "loss", gain = 25, honor = 700 }),
    } }
    w:Login()
    local v = w.ns.Stats.RankView()
    T.ok(v.capped)
    for _, row in ipairs(v.rows) do
        T.eq(row.pph, 0)
    end
    T.eq(v.best.key, "2997")
    T.near(Row(v, "2997").honorWin, 900)
end)

T.test("a rank up guaranteed in one match comes first on a tie", function()
    local S = H.LoggedIn().ns.Stats
    local a = { canEnter = true, pph = 100, win = 100, loss = 25, lossesNeeded = 2 }
    local b = { canEnter = true, pph = 100, win = 100, loss = 25, lossesNeeded = 1 }
    local c = { canEnter = true, pph = 50, win = 100, loss = 25, lossesNeeded = 1 }
    local best, set = S.PickBest({ a, b, c }, false)
    T.eq(best, b)
    T.ok(set[b])
    T.no(set[a])
    T.eq(S.MatchesNeeded(700, 100), 7)
    T.eq(S.MatchesNeeded(10, 100), 1)
    T.eq(S.MatchesNeeded(700, 0), nil)
    T.eq(S.MatchesNeeded(nil, 100), nil)
end)

-- Statistics of the Battlegrounds tab on a known data set.
-- Oldest first, as in the saved data. The current week runs from Wednesday
-- 2 December 07:00 to Wednesday 9 December 07:00.
local function Dataset()
    local thisWeek = NOW - 3600         -- Tuesday 8 December
    local lastWeek = NOW - 7 * 86400    -- Tuesday 1 December
    local twoWeeks = NOW - 14 * 86400   -- Tuesday 24 November
    return {
        H.Match({ time = twoWeeks, result = "win", gain = 100, duration = 1200, honor = 260, season = 0 }),
        H.Match({ time = lastWeek, result = "win", gain = 100, duration = 800, honor = 280, hk = 30, kb = 9,
            deaths = 0 }),
        H.Match({ time = thisWeek, result = "win", gain = 100, duration = 1000, honor = 300, hk = 20, kb = 5,
            deaths = 2, damage = 50000, healing = 1000 }),
        H.Match({ time = thisWeek + 10, result = "loss", gain = 25, duration = 1400, honor = 100, hk = 10, kb = 1,
            deaths = 6, cta = true }),
        H.Match({ time = thisWeek + 20, char = "Brisa Vale", result = "win", duration = 900, honor = 250 }),
        H.Match({ time = thisWeek + 30, faction = "Horde", char = "Corvin Ashdown", result = "loss", duration = 1100 }),
        H.Match({ time = thisWeek + 40, key = "529", result = "left", duration = nil, stay = 300 }),
    }
end

T.test("Statistics tab: every filter", function()
    local queues = {
        { char = "Testchar Brightwood", key = "489", faction = "Alliance", tag = 120, season = 1, popAt = NOW - 4000,
            outcome = "entered" },
        { char = "Testchar Brightwood", key = "489", faction = "Alliance", tag = 240, season = 1, popAt = NOW - 5000,
            outcome = "expired" },
        { char = "Corvin Ashdown", key = "489", faction = "Horde", tag = 600, season = 1, popAt = NOW - 6000 },
    }
    local w = WithData(Dataset(), queues)
    local S = w.ns.Stats
    -- Current character, all time, current faction, everything.
    local stats = S.BattlegroundStats({ char = "current", period = "all", faction = "current", cta = "all" })
    local wsg = stats.byKey["489"]
    T.eq(wsg.matches, 4)
    T.eq(wsg.wins, 3)
    T.eq(wsg.losses, 1)
    T.near(wsg.winRate, 0.75)
    T.near(wsg.duration, (1000 + 1400 + 800 + 1200) / 4)
    T.near(wsg.honor, (300 + 100 + 280 + 260) / 4)
    T.near(wsg.honorWin, (300 + 280 + 260) / 3)
    T.near(wsg.honorLoss, 100)
    T.near(wsg.hk, 20, 1e-9) -- (20 + 10 + 30) / 3
    T.near(wsg.kb, 5)
    T.near(wsg.deaths, (2 + 6 + 0) / 3)
    T.near(wsg.damage, 50000)
    T.eq(wsg.tagN, 2, "expired invitations count too")
    T.near(wsg.tagMean, 180)
    T.eq(wsg.tagMedian, 180)
    T.eq(wsg.records.hk.value, 30)
    T.eq(wsg.records.kb.value, 9)
    T.eq(wsg.records.honor.value, 300)
    T.eq(wsg.records.fastest.value, 800)
    T.eq(wsg.records.longest.value, 1400)
    T.eq(stats.byKey["529"].left, 1)
    T.eq(stats.total.matches, 5)
    -- Streaks, oldest to newest: win, win, win, loss.
    T.eq(wsg.streakType, "loss")
    T.eq(wsg.streak, 1)
    T.eq(wsg.bestWin, 3)
    T.eq(wsg.bestLoss, 1)
    -- Period filters.
    stats = S.BattlegroundStats({ char = "current", period = "week", faction = "current", cta = "all" })
    T.eq(stats.byKey["489"].matches, 2)
    stats = S.BattlegroundStats({ char = "current", period = "lastweek", faction = "current", cta = "all" })
    T.eq(stats.byKey["489"].matches, 1)
    stats = S.BattlegroundStats({ char = "current", period = "season", faction = "current", cta = "all" })
    T.eq(stats.byKey["489"].matches, 3, "the match of season 0 is left out")
    -- Character and faction filters.
    stats = S.BattlegroundStats({ char = "all", period = "all", faction = "current", cta = "all" })
    T.eq(stats.byKey["489"].matches, 5)
    stats = S.BattlegroundStats({ char = "all", period = "all", faction = "all", cta = "all" })
    T.eq(stats.byKey["489"].matches, 6)
    T.eq(stats.byKey["489"].tagN, 3)
    -- Call to Arms filters.
    stats = S.BattlegroundStats({ char = "current", period = "all", faction = "current", cta = "only" })
    T.eq(stats.byKey["489"].matches, 1)
    stats = S.BattlegroundStats({ char = "current", period = "all", faction = "current", cta = "without" })
    T.eq(stats.byKey["489"].matches, 3)
end)

T.test("Statistics tab: the queue times of the faction played only, the battleground filter", function()
    local queues = {
        { char = "Testchar Brightwood", key = "489", faction = "Alliance", tag = 120, season = 1, popAt = NOW - 4000 },
        { char = "Brisa Vale", key = "489", faction = "Alliance", tag = 240, season = 1, popAt = NOW - 5000 },
        { char = "Corvin Ashdown", key = "489", faction = "Horde", tag = 600, season = 1, popAt = NOW - 6000 },
    }
    local w = WithData(Dataset(), queues)
    local S = w.ns.Stats
    local filters = { char = "all", period = "all", faction = "all", cta = "all", bg = "all" }
    local stats = S.BattlegroundStats(filters)
    T.eq(stats.byKey["489"].tagN, 3, "without tagFaction: every queue")
    T.eq(stats.byKey["489"].matches, 6, "the matches of both factions")
    filters.tagFaction = "Alliance"
    stats = S.BattlegroundStats(filters)
    T.eq(stats.byKey["489"].tagN, 2, "the Horde queue is left out")
    T.near(stats.byKey["489"].tagMean, 180)
    T.eq(stats.byKey["489"].matches, 6, "the matches stay")
    T.eq(stats.total.tagN, 2)
    filters.tagFaction = "Horde"
    T.eq(S.BattlegroundStats(filters).byKey["489"].tagN, 1, "another cache entry")
    filters.bg = "529"
    stats = S.BattlegroundStats(filters)
    T.eq(stats.total.matches, 1, "only the matches of that battleground")
end)

T.test("the cache is cleared by a new match", function()
    local w = WithData(Dataset())
    local S = w.ns.Stats
    local filters = { char = "current", period = "all", faction = "current", cta = "all" }
    local first = S.BattlegroundStats(filters)
    T.eq(S.BattlegroundStats(filters), first, "same object while nothing changes")
    w:PlayMatch("Warsong Gulch", 489, { points = 100 })
    local second = S.BattlegroundStats(filters)
    T.ok(second ~= first)
    T.eq(second.byKey["489"].matches, 5)
end)

T.test("today and session", function()
    local w = H.LoggedIn()
    w:Advance(5)
    w:PlayMatch("Warsong Gulch", 489, { points = 100, score = { honorGained = 200, killingBlows = 1, deaths = 1 },
        kills = 4 })
    w:PlayMatch("Arathi Basin", 529, { result = "loss", points = 25, kills = 2 })
    local today = w.ns.Stats.Today()
    T.eq(today.matches, 2)
    T.eq(today.wins, 1)
    T.eq(today.losses, 1)
    T.eq(today.points, 125)
    T.eq(today.honor, 200)
    T.eq(today.hk, 6)
    local session = w.ns.Stats.Session()
    T.eq(session.matches, 2)
    T.eq(session.kills, 6)
    w:Reload()
    T.eq(w.ns.Stats.Session().matches, 2, "a /reload keeps the session")
    w:Relog()
    T.eq(w.ns.Stats.Session().matches, 0, "a new login starts a new session")
    T.eq(w.ns.Stats.Today().matches, 2)
    local list = w.ns.Stats.TodayMatches()
    T.eq(#list, 2)
    T.eq(list[1].key, "489", "oldest first")
    T.eq(list[2].key, "529")
end)

T.test("the matches of today: this character only, not the day before", function()
    local w = H.LoggedIn()
    local day, yesterday = w.ns.GetDayKey(0), w.ns.GetDayKey(1)
    w.ns.db.matches = {
        H.Match({ time = NOW - 86400, day = yesterday, result = "win" }),
        H.Match({ time = NOW - 600, day = day, result = "loss" }),
        H.Match({ time = NOW - 500, day = day, char = "Brisa Vale", result = "win" }),
        H.Match({ time = NOW - 400, day = day, result = "win" }),
    }
    local list = w.ns.Stats.TodayMatches()
    T.eq(#list, 2)
    T.eq(list[1].result, "loss")
    T.eq(list[2].result, "win")
    T.eq(w.ns.Stats.Today().matches, 2, "the same matches as the counts")
end)

T.test("characters: cap left, not played this week, sorting", function()
    local w = H.World()
    local weekKey = NOW + 17 * 3600
    w.saved.BattleLedgerForeverDB = {
        version = 1,
        characters = {
            ["Ardan Stonebrook"] = { name = "Ardan", surname = "Stonebrook", class = "MAGE", level = 60,
                faction = "Horde", kills = 5000, lastSeen = NOW - 3600,
                rank = { rank = 5, total = 6000, capTotal = 6750, capRank = 6, weekKey = weekKey, time = NOW - 3600 } },
            ["Brisa Vale"] = { name = "Brisa", surname = "Vale", class = "PRIEST", level = 30, faction = "Alliance",
                kills = 10, lastSeen = NOW - WEEK,
                rank = { rank = 4, total = 4000, capTotal = 5250, capRank = 5, weekKey = weekKey - WEEK } },
            ["Corvin Ashdown"] = { name = "Corvin", surname = "Ashdown", kills = 1, ignored = true,
                rank = { rank = 6, total = 6750, capTotal = 6750, weekKey = weekKey } },
        },
        matches = { H.Match({ char = "rpf:Delia", time = NOW - 100 }), H.Match({ char = "rpf:Delia" }) },
    }
    w:Login()
    local rows, ignored = w.ns.Stats.CharacterRows(false, "rank", true)
    T.eq(ignored, 1)
    local byKey = {}
    for _, r in ipairs(rows) do
        byKey[r.key] = r
    end
    T.no(byKey["Corvin Ashdown"], "ignored characters hidden")
    T.eq(byKey["Ardan Stonebrook"].capLeft, 750)
    T.eq(byKey["Brisa Vale"].capLeft, 2750, "this week's cap (6,750) minus the last total known")
    T.ok(byKey["Brisa Vale"].notThisWeek)
    T.eq(byKey["Testchar Brightwood"].capLeft, 4750)
    T.eq(byKey["Testchar Brightwood"].isCurrent, true)
    T.eq(byKey["rpf:Delia"].pseudo, true)
    T.eq(byKey["rpf:Delia"].rpfMatches, 2)
    T.eq(byKey["rpf:Delia"].name, "Delia (RPF)")
    T.eq(rows[1].key, "Ardan Stonebrook", "highest rank first")
    T.eq(rows[#rows].key, "rpf:Delia", "imported names without a character last")
    rows = w.ns.Stats.CharacterRows(true, "name", false)
    T.eq(rows[1].key, "Ardan Stonebrook")
    T.eq(#rows, 5)
    for _, r in ipairs(rows) do
        if r.key == "Corvin Ashdown" then
            T.ok(r.capReached)
        end
    end
end)
