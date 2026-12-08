-- Honorable kills: totals, days, account, chart series.
local T, H = ...

T.test("lifetime count and days are saved at login", function()
    local w = H.LoggedIn()
    local entry = w.ns.Char()
    T.eq(entry.kills, 1200)
    T.eq(entry.days["2026-12-08"], 10)
    T.eq(entry.days["2026-12-07"], 25, "yesterday completes a day played without the add-on")
    local s = w.ns.Kills.Collect()
    T.eq(s.lifetime, 1200)
    T.eq(s.today, 10)
    T.eq(s.yesterday, 25)
    T.eq(s.thisWeek, 60)
    T.eq(s.lastWeek, 140)
    T.eq(s.account, 1200)
end)

T.test("a kill updates the counts once", function()
    local w = H.LoggedIn()
    local changes = 0
    w.ns.Listen("KILLS_CHANGED", function() changes = changes + 1 end)
    w.state.pvp.today = 11
    w.state.pvp.lifetime = 1201
    w:Fire("PLAYER_PVP_KILLS_CHANGED")
    w:Fire("CHAT_MSG_COMBAT_HONOR_GAIN")
    w:Advance(2)
    T.eq(changes, 1)
    T.eq(w.ns.Char().kills, 1201)
    T.eq(w.ns.Char().days["2026-12-08"], 11)
end)

T.test("a day's count only goes up, and 0 never erases a total", function()
    local w = H.LoggedIn()
    w.state.pvp.today = 3
    w.state.pvp.lifetime = 0
    w.ns.Kills.Collect()
    T.eq(w.ns.Char().days["2026-12-08"], 10)
    T.eq(w.ns.Char().kills, 1200)
end)

T.test("the statistic is used when the lifetime count is missing", function()
    local w = H.World()
    w.state.pvp.lifetime = nil
    w.state.pvp.statistic = 4321
    w:Login()
    T.eq(w.ns.Char().kills, 4321)
end)

T.test("hidden counts keep the last ones, and are read again after combat", function()
    local w = H.LoggedIn()
    w:SetSecret("kills", true)
    w.state.pvp.today = 15
    local s = w.ns.Kills.Collect()
    T.eq(s.today, 10, "last value known")
    T.eq(s.lifetime, 1200)
    T.ok(w.ns.Kills.hidden)
    w:SetSecret("kills", false)
    w:Fire("PLAYER_REGEN_ENABLED")
    T.eq(w.ns.Char().days["2026-12-08"], 15)
    T.no(w.ns.Kills.hidden)
end)

T.test("account total leaves the ignored characters out", function()
    local w = H.World()
    w.saved.BattleLedgerForeverDB = {
        version = 1,
        characters = {
            ["Ardan Stonebrook"] = { name = "Ardan", surname = "Stonebrook", kills = 500 },
            ["Brisa Vale"] = { name = "Brisa", surname = "Vale", kills = 300, ignored = true },
        },
    }
    w:Login()
    local K = w.ns.Kills
    T.eq(K.AccountTotal(), 1700)
    T.eq(K.AccountTotal("Ardan Stonebrook"), 1200)
    local list = K.SortedCharacters(true)
    T.eq(list[1].key, "Testchar Brightwood")
    T.eq(list[2].key, "Ardan Stonebrook")
    T.eq(list[3].key, "Brisa Vale", "ignored ones last")
    T.eq(#K.SortedCharacters(false), 2)
end)

T.test("chart series: totals, battlegrounds and open world per day", function()
    local w = H.World()
    w.saved.BattleLedgerForeverDB = {
        version = 1,
        characters = {
            ["Testchar Brightwood"] = {
                name = "Testchar", surname = "Brightwood", kills = 1000,
                days = { ["2026-12-02"] = 40, ["2026-12-05"] = 12, ["2026-12-06"] = 30 },
            },
            ["Brisa Vale"] = { name = "Brisa", surname = "Vale", kills = 300, days = { ["2026-12-05"] = 8 } },
            ["Corvin Ashdown"] = { name = "Corvin", surname = "Ashdown", kills = 99, ignored = true,
                days = { ["2026-12-05"] = 50 } },
        },
        matches = {
            { time = 1, day = "2026-12-05", char = "Testchar Brightwood", key = "489", result = "win", hk = 9 },
            { time = 2, day = "2026-12-05", char = "Brisa Vale", key = "489", result = "win", hk = 5 },
            { time = 3, day = "2026-12-06", char = "Testchar Brightwood", key = "489", result = "loss", hk = 30 },
            { time = 4, day = "2026-12-05", char = "Corvin Ashdown", key = "489", result = "win", hk = 20 },
            -- A match whose kills are more than the saved day (day not saved).
            { time = 5, day = "2026-12-04", char = "Testchar Brightwood", key = "529", result = "win", hk = 7 },
        },
    }
    w:Login()
    local K = w.ns.Kills
    local series = K.Series("char", 7)
    T.eq(#series, 7)
    T.eq(series[1].day, "2026-12-02")
    T.eq(series[7].day, "2026-12-08")
    local byDay = {}
    for _, item in ipairs(series) do
        byDay[item.day] = item
    end
    T.eq(byDay["2026-12-02"].total, 40)
    T.eq(byDay["2026-12-02"].bg, 0)
    T.eq(byDay["2026-12-05"].total, 12)
    T.eq(byDay["2026-12-05"].bg, 9)
    T.eq(byDay["2026-12-05"].world, 3)
    T.eq(byDay["2026-12-06"].world, 0)
    T.eq(byDay["2026-12-04"].total, 7, "a recorded match counts even if the day was not saved")
    T.eq(byDay["2026-12-03"].total, 0, "a day without kills is an empty bar")
    T.eq(byDay["2026-12-08"].total, 10, "today, from the game")
    local account = K.Series("account", 7)
    for _, item in ipairs(account) do
        byDay[item.day] = item
    end
    T.eq(byDay["2026-12-05"].total, 20, "12 + 8, without the ignored character")
    T.eq(byDay["2026-12-05"].bg, 14)
    T.eq(byDay["2026-12-05"].world, 6)
    local summary = K.Summary(series)
    T.eq(summary.total, 40 + 7 + 12 + 30 + 10 + 25)
    T.eq(summary.best.day, "2026-12-02")
    T.eq(summary.played, 6)
    T.near(summary.average, 124 / 6, 1e-9)
    local day, count = K.BestDayEver("char")
    T.eq(day, "2026-12-02")
    T.eq(count, 40)
end)

T.test("no day recorded: empty series, no error", function()
    local w = H.World()
    w.state.pvp.today = 0
    w.state.pvp.yesterday = 0
    w:Login()
    local series = w.ns.Kills.Series("account", 90)
    T.eq(#series, 90)
    local summary = w.ns.Kills.Summary(series)
    T.eq(summary.total, 0)
    T.eq(summary.best, nil)
    T.eq(summary.average, nil)
    T.eq(w.ns.Kills.BestDayEver("char"), nil)
end)
