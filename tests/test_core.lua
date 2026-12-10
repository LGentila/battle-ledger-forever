-- Core: safe reads, formatting, days and weeks, saved data, characters, log.
local T, H = ...
local Mock = H.Mock

T.test("safe reads refuse secret, missing and invalid values", function()
    local ns = H.LoggedIn().ns
    local s = Mock.Secret(12)
    T.no(ns.IsUsable(s))
    T.no(ns.IsUsable(nil))
    T.ok(ns.IsUsable(0))
    T.eq(ns.Number(s), nil)
    T.eq(ns.Number("12"), 12)
    T.eq(ns.Number(0 / 0), nil)
    T.eq(ns.Number(math.huge), nil)
    T.eq(ns.PositiveNumber(0), nil)
    T.eq(ns.NonNegative(0), 0)
    T.eq(ns.NonNegative(-1), nil)
    T.eq(ns.String(""), nil)
    T.eq(ns.String(Mock.Secret("x")), nil)
    T.eq(ns.Bool(false), false)
    T.eq(ns.Bool(Mock.Secret(true)), nil)
    T.eq(ns.SafeCall(nil), nil)
    T.eq(ns.SafeCall(function() error("x") end), nil)
    local a, b = ns.SafeCall(function(x) return x, x + 1 end, 1)
    T.eq(a, 1)
    T.eq(b, 2)
end)

T.test("median and mean", function()
    local ns = H.LoggedIn().ns
    T.eq(ns.Median({}), nil)
    T.eq(ns.Median({ 150, 100, 140 }), 140)
    T.eq(ns.Median({ 100, 151 }), 126)
    T.eq(ns.Mean({ 1, 2, 3, 6 }), 3)
    T.eq(ns.Mean({}), nil)
end)

T.test("names are compared without capitals or accents", function()
    local ns = H.LoggedIn().ns
    T.eq(ns.Fold("\195\142les des Sombrelances"), "iles des sombrelances")
    T.eq(ns.Fold("Vall\195\169e d\226\128\153Alterac"), "vallee d'alterac")
    T.eq(ns.Fold("  Goulet   des  Chanteguerres "), "goulet des chanteguerres")
    T.eq(ns.Fold(nil), "")
end)

T.test("numbers and times in English", function()
    local ns = H.LoggedIn().ns
    T.eq(ns.FormatNumber(1234567), "1,234,567")
    T.eq(ns.FormatNumber(-1500), "-1,500")
    T.eq(ns.FormatNumber(999), "999")
    T.eq(ns.FormatNumber(Mock.Secret(5)), "-")
    T.eq(ns.FormatTime(3725), "1 h 02 min")
    T.eq(ns.FormatTime(90000), "1 d 1 h")
    T.eq(ns.FormatTime(20), "1 min")
    T.eq(ns.FormatTime(nil), "-")
    T.eq(ns.FormatShortTime(45), "45 s")
    T.eq(ns.FormatClock(75), "1:15")
    T.eq(ns.FormatPercent(0.666), "67%")
end)

T.test("numbers and times in French", function()
    local ns = H.LoggedIn({ locale = "frFR" }).ns
    T.eq(ns.FormatNumber(1234567), "1 234 567")
    T.eq(ns.FormatTime(90000), "1 j 1 h")
    T.eq(ns.FormatPercent(0.5), "50 %")
    T.eq(ns.L.COLON, " : ")
end)

T.test("game day follows the daily reset, not midnight", function()
    local w = H.LoggedIn()
    local ns = w.ns
    -- Tuesday 8 December, 14:00; the daily reset is at 07:00.
    T.eq(ns.GetDayKey(0), "2026-12-08")
    T.eq(ns.GetDayKey(1), "2026-12-07")
    w:Advance(13 * 3600) -- Wednesday 03:00, before the reset
    T.eq(ns.GetDayKey(0), "2026-12-08")
    w:Advance(4 * 3600 + 60) -- Wednesday 07:01
    T.eq(ns.GetDayKey(0), "2026-12-09")
    T.eq(ns.GetDayKey(1), "2026-12-08")
end)

T.test("game day with a reset in the evening", function()
    local w = H.World()
    w.state.resetHour = 22
    w:Login()
    local ns = w.ns
    -- 14:00 on the 8th: the day started at 22:00 on the 7th and ends at 22:00
    -- on the 8th, its middle is on the 8th.
    T.eq(ns.GetDayKey(0), "2026-12-08")
    w:Advance(9 * 3600) -- 23:00 on the 8th: a new day, mostly on the 9th
    T.eq(ns.GetDayKey(0), "2026-12-09")
end)

T.test("game day of a past moment", function()
    local w = H.LoggedIn()
    local ns = w.ns
    T.eq(ns.DayKeyForTime(Mock.DEFAULT_NOW - 3600), "2026-12-08")
    T.eq(ns.DayKeyForTime(Mock.DEFAULT_NOW - 8 * 3600), "2026-12-07", "06:00, before the reset")
    T.eq(ns.DayKeyForTime(Mock.DEFAULT_NOW - 3 * 86400), "2026-12-05")
end)

T.test("week key is the next weekly reset rounded to the hour", function()
    local w = H.LoggedIn()
    local ns = w.ns
    local reset = Mock.DEFAULT_NOW + 17 * 3600 -- Wednesday 07:00
    T.eq(ns.WeekKey(), reset)
    T.eq(ns.WeekKey(-1), reset - 7 * 86400)
    w:Advance(17 * 3600 + 30)
    T.eq(ns.WeekKey(), reset + 7 * 86400)
    w:SetSecret("reset", true)
    T.eq(ns.WeekKey(), nil, "hidden reset: no key")
end)

T.test("first run creates the saved data with its defaults", function()
    local w = H.LoggedIn()
    local ns = w.ns
    local db = w.env.BattleLedgerForeverDB
    T.ok(ns.isFirstRun)
    T.eq(db.version, 2)
    T.ok(db.contributorId:match("^[0-9a-z]+$") and #db.contributorId == 8, "anonymous contributor id")
    T.eq(db.settings.minimap.shown, true)
    T.eq(db.settings.counter.shown, false)
    T.ok(db.characters["Testchar Brightwood"], "current character saved")
    T.eq(db.characters["Testchar Brightwood"].level, 47)
    T.eq(db.characters["Testchar Brightwood"].faction, "Alliance")
    local id = db.contributorId
    db.settings.minimap.shown = false
    db.settings.alerts.cap = nil -- a setting added in a later version
    w:Reload()
    db = w.env.BattleLedgerForeverDB
    T.no(w.ns.isFirstRun)
    T.eq(db.contributorId, id, "the id is drawn once")
    T.eq(db.settings.minimap.shown, false, "settings are kept")
    T.eq(db.settings.alerts.cap, true, "missing settings get their default")
end)

T.test("data of a newer version is not downgraded", function()
    local w = H.World()
    w.saved.BattleLedgerForeverDB = { version = 3, matches = {} }
    w:Login()
    T.eq(w.env.BattleLedgerForeverDB.version, 3)
end)

T.test("version 1 data gets the settings of the new window, and keeps the rest", function()
    local w = H.World()
    w.saved.BattleLedgerForeverDB = {
        version = 1,
        settings = {
            window = { tab = "history", welcomeDismissed = true },
            filters = {
                bg = { char = "all", period = "week", faction = "current", cta = "only" },
                history = { char = "all", period = "all", faction = "all", cta = "all", bg = "all" },
            },
            kills = { days = 7, scope = "account" },
            characters = { sort = "seen", desc = false, showIgnored = true },
        },
        positions = {
            ["pvp:PVPRankFrame"] = { point = "TOPLEFT", x = 10, y = -10 },
            main = { point = "TOPLEFT", x = 5, y = -5 },
        },
        matches = { { time = 1, char = "Brisa Vale", key = "489", result = "win" } },
    }
    w:Login()
    local db = w.env.BattleLedgerForeverDB
    T.eq(db.version, 2)
    local s = db.settings
    T.eq(s.window.tab, "summary", "the History tab is gone")
    T.eq(s.window.welcomeDismissed, true, "kept")
    T.eq(s.window.withPvP, true, "a new setting gets its default")
    T.eq(s.filters.bg.char, "all", "kept")
    T.eq(s.filters.bg.period, "week", "kept")
    T.eq(s.filters.bg.faction, nil)
    T.eq(s.filters.bg.cta, nil)
    T.eq(s.filters.history, nil)
    T.eq(s.kills, nil)
    T.eq(s.characters.sort, "rank", "no more column of the last login")
    T.eq(s.characters.showIgnored, true, "kept")
    T.eq(db.positions["pvp:PVPRankFrame"], nil, "the PvP button has a new place")
    T.ok(db.positions.main, "the window keeps its place")
    T.eq(#db.matches, 1, "the matches are kept")
end)

T.test("version 1: the tab that was open becomes the tab that replaces it", function()
    local tabs = {
        overview = "summary", ranks = "summary", battlegrounds = "statistics", history = "summary",
        kills = "summary", characters = "characters",
    }
    for old, new in pairs(tabs) do
        local w = H.World()
        w.saved.BattleLedgerForeverDB = { version = 1, settings = { window = { tab = old } } }
        w:Login()
        T.eq(w.env.BattleLedgerForeverDB.settings.window.tab, new, old)
    end
end)

T.test("character keys", function()
    local ns = H.LoggedIn().ns
    T.eq(ns.MakeKey({ name = "Ardan", surname = "Stonebrook", realm = "" }), "Ardan Stonebrook")
    T.eq(ns.MakeKey({ name = "Ardan", realm = "CAMWOW EU5 Realm 8 PvP" }), "Ardan-CAMWOW EU5 Realm 8 PvP")
    T.eq(ns.MakeKey({ name = "Ardan", realm = "" }), "Ardan")
    T.eq(ns.FirstName("Ardan Stonebrook"), "Ardan")
    T.eq(ns.FirstName("Ardan-CAMWOW EU5 Realm 8 PvP"), "Ardan")
    T.eq(ns.FirstName("rpf:Ardan"), "Ardan")
    T.eq(ns.CharacterName("rpf:Ardan"), "Ardan (RPF)")
    T.eq(ns.charKey, "Testchar Brightwood")
end)

T.test("older entries of the current character are merged", function()
    local w = H.World()
    w.saved.BattleLedgerForeverDB = {
        version = 1,
        characters = {
            ["Testchar-CAMWOW EU5 Realm 8 PvP"] = {
                name = "Testchar", realm = "CAMWOW EU5 Realm 8 PvP", class = "WARRIOR", kills = 900,
                days = { ["2026-11-10"] = 12, ["2026-11-11"] = 5 },
            },
            ["Testchar"] = { name = "Testchar", realm = "", kills = 1100, days = { ["2026-11-11"] = 9 }, ignored = true },
            ["Testchar Otherfamily"] = { name = "Testchar", surname = "Otherfamily", kills = 3 },
            ["Brisa Vale"] = { name = "Brisa", surname = "Vale", class = "MAGE", kills = 40 },
        },
        matches = {
            { time = 1, char = "Testchar-CAMWOW EU5 Realm 8 PvP", key = "489", result = "win" },
            { time = 2, char = "Brisa Vale", key = "489", result = "loss" },
        },
    }
    w:Login()
    local db = w.env.BattleLedgerForeverDB
    local entry = db.characters["Testchar Brightwood"]
    T.ok(entry)
    T.no(db.characters["Testchar-CAMWOW EU5 Realm 8 PvP"], "old realm key merged")
    T.no(db.characters["Testchar"], "key without surname merged")
    T.ok(db.characters["Testchar Otherfamily"], "another family name is another character")
    T.ok(db.characters["Brisa Vale"])
    T.eq(entry.kills, 1200, "the game's count, higher than the old ones")
    T.eq(entry.days["2026-11-10"], 12)
    T.eq(entry.days["2026-11-11"], 9, "the highest count of a day is kept")
    T.eq(entry.ignored, true)
    T.eq(db.matches[1].char, "Testchar Brightwood", "matches follow")
    T.eq(db.matches[2].char, "Brisa Vale")
end)

T.test("hidden name at login: the character is read after combat", function()
    local w = H.World()
    w:SetSecret("name", true)
    w:Login()
    T.eq(w.ns.charKey, nil)
    w:SetSecret("name", false)
    w:Fire("PLAYER_REGEN_ENABLED")
    T.eq(w.ns.charKey, "Testchar Brightwood")
    T.eq(w.ns.Char().kills, 1200, "its lifetime kills are saved at once")
end)

T.test("the session starts at login, not at a reload", function()
    local w = H.LoggedIn()
    local start = w.ns.Char().session.start
    T.eq(start, Mock.DEFAULT_NOW)
    T.eq(w.ns.Char().session.kills, 10)
    w:Advance(600)
    w:Reload()
    T.eq(w.ns.Char().session.start, start, "kept after /reload")
    w:Advance(600)
    w:Relog()
    T.eq(w.ns.Char().session.start, Mock.DEFAULT_NOW + 1200, "new session after a reconnection")
end)

T.test("the log keeps the last 200 lines, without names", function()
    local w = H.LoggedIn()
    local ns = w.ns
    for i = 1, 250 do
        ns.Log("test", "line %d %s", i, Mock.Secret(1))
    end
    local lines = ns.LogLines()
    T.eq(#lines, 200)
    T.contains(lines[200], "line 250 <secret>")
    T.contains(lines[1], "line 51 ")
    for _, line in ipairs(lines) do
        T.notContains(line, "Testchar")
    end
end)

T.test("chat messages start with the add-on name", function()
    local w = H.LoggedIn()
    w:ClearChat()
    w.ns.Print("hello")
    T.eq(w.chat[1], "|cffffd100Battle Ledger Forever|r: hello")
    local fr = H.LoggedIn({ locale = "frFR" })
    fr:ClearChat()
    fr.ns.Print("salut")
    T.eq(fr.chat[1], "|cffffd100Battle Ledger Forever|r : salut")
end)

T.test("no message is ever sent to other players", function()
    local w = H.LoggedIn()
    w:PlayMatch("Warsong Gulch", 489, { points = 100 })
    T.eq(#w.addonMessages, 0)
end)
