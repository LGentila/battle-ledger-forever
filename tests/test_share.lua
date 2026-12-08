-- Share codes: making, reading and using them.
local T, H = ...
local Mock = H.Mock

local NOW = Mock.DEFAULT_NOW
local DAY = 86400

-- A world whose player has measures: matches in Warsong Gulch (489) and
-- Arathi Basin (529), and queue times.
local function Measured(opts)
    opts = opts or {}
    local w = H.LoggedIn(opts)
    local db = w.ns.db
    db.contributorId = opts.id or "abc12345"
    local list = {}
    for i = 1, 4 do
        table.insert(list, H.Match({ time = NOW - i * 3600, key = "489", result = "win", gain = 100, honor = 240,
            duration = 1100 }))
        table.insert(list, H.Match({ time = NOW - i * 3600 - 1800, key = "529", result = "loss", gain = 30,
            honor = 150, duration = 1500 }))
    end
    table.insert(list, H.Match({ time = NOW - 20000, key = "489", result = "win", cta = true, gain = 150,
        honor = 300, duration = 1000 }))
    table.sort(list, function(a, b) return a.time < b.time end)
    for _, m in ipairs(list) do
        table.insert(db.matches, m)
    end
    for i = 1, 3 do
        table.insert(db.queues, { key = "489", faction = "Alliance", tag = 300 + i * 60, outcome = "entered",
            char = "Testchar Brightwood", season = 1 })
    end
    table.insert(db.queues, { key = "529", faction = "Horde", tag = 120, outcome = "entered",
        char = "Testchar Brightwood", season = 1 })
    w.ns.Stats.Invalidate()
    return w
end

-- A world without measures, with a known contributor identifier.
local function Other(opts)
    local w = H.LoggedIn(opts)
    w.ns.db.contributorId = "zzz99999"
    return w
end

local function Data(fields)
    local data = { version = "1.0.0", build = "1.60.1.64321", season = 1, week = 2, time = NOW - 60,
        contributor = "qqq11111", values = {} }
    for k, v in pairs(fields or {}) do
        data[k] = v
    end
    return data
end

T.test("a code holds no name, only safe characters, and stays short", function()
    local w = Measured()
    local code, count = w.ns.Share.MakeCode()
    T.ok(code, "a code")
    T.ok(code:match("^BLF1:[0-9a-z%.%-]+$"), "letters, digits, - and . only: " .. code)
    T.ok(#code < 1000)
    T.eq(count, 9)
    T.notContains(code, "Testchar")
    T.notContains(code:lower(), "warsong")
    for _, c in ipairs({ "|", "*", "_", "~", "`" }) do
        T.notContains(code, c)
    end
    T.contains(code, ".abc12345.", "the anonymous contributor identifier")
    -- Nothing measured: nothing to share.
    local fresh = H.LoggedIn()
    T.eq(fresh.ns.Share.MakeCode(), nil)
end)

T.test("export then import gives the same values, from an English to a French client", function()
    local a = Measured()
    local code = a.ns.Share.MakeCode()
    local data = a.ns.Share.Decode(code)
    T.eq(data.values["489"].pw[1], 100)
    T.eq(data.values["489"].pw[2], 4)
    T.eq(data.values["489"].pwh[1], 150)
    T.eq(data.values["489"].ta[1], 420, "median queue time")
    T.eq(data.values["529"].pl[1], 30)
    T.eq(data.values["529"].th[1], 120)
    T.eq(data.values["529"].d[1], 1500)
    T.eq(data.values["529"].hl[1], 150)

    local b = Other({ locale = "frFR" })
    local ok, message = b.ns.Share.Import(code)
    T.ok(ok, message)
    T.eq(message, "Code du joueur abc12345 importé, valeurs : 9.")
    local stored = b.ns.db.community.abc12345
    T.ok(Mock.DeepEqual(stored.values, data.values), "the same values")
    T.eq(stored.version, "1.0.0")
    T.eq(stored.build, "1.60.1.64321")
    T.eq(stored.season, 1)
    T.eq(stored.week, 2)
    T.eq(stored.time, NOW)
    local again = b.ns.Share.Encode({ version = stored.version, build = stored.build, season = stored.season,
        week = stored.week, time = stored.time, contributor = "abc12345", values = stored.values })
    T.eq(again, code, "encoded again: the same code")
    -- The French client uses them until it has its own measures.
    local value, source, n, players = b.ns.Stats.Points("489", "Goulet des Chanteguerres", "win", false)
    T.eq(value, 100)
    T.eq(source, "community")
    T.eq(n, 4)
    T.eq(players, 1)
    local tag, tagSource = b.ns.Stats.QueueTime("489", "Alliance")
    T.eq(tag, 420)
    T.eq(tagSource, "community")
end)

T.test("a code changed by one character is refused", function()
    local a = Measured()
    local code = a.ns.Share.MakeCode()
    local b = Other()
    local Sh = b.ns.Share
    local alphabet = "0123456789abcdefghijklmnopqrstuvwxyz.-"
    for i = 1, #code do
        local c = code:sub(i, i)
        local pos = alphabet:find(c, 1, true)
        local replacement = pos and alphabet:sub(pos % #alphabet + 1, pos % #alphabet + 1) or "x"
        local changed = code:sub(1, i - 1) .. replacement .. code:sub(i + 1)
        local ok = Sh.Import(changed)
        T.no(ok, "changed at " .. i .. ": " .. changed)
    end
    T.eq(next(b.ns.db.community), nil, "nothing imported")
    local payload = code:match("^BLF1:(.*)$")
    local first = payload:sub(1, 1) == "1" and "2" or "1"
    T.eq(select(2, Sh.Import("BLF1:" .. first .. payload:sub(2))), "Damaged code (wrong checksum): copy it again, whole.")
    T.eq(select(2, Sh.Import("BLF2:" .. payload)), "Code of a newer version (BLF2): update the add-on.")
    T.eq(select(2, Sh.Import("BLF1:" .. payload:gsub("%.", "..", 1))), "Damaged code (wrong checksum): copy it again, whole.")
    T.eq(select(2, Sh.Import("BLF1:abc")), "Damaged code (unreadable): copy it again, whole.")
    T.ok(Sh.Import(code), "the code as it was")
end)

T.test("values out of range are ignored", function()
    local b = Other()
    local Sh = b.ns.Share
    local code = Sh.Encode(Data({ values = { ["489"] = {
        pw = { 900, 3 }, pl = { 25, 3 }, ta = { 9000, 2 }, d = { 30, 5 }, hw = { 240, 0 }, hl = { 150, 4 },
    } } }))
    local ok, message = Sh.Import(code)
    T.ok(ok, message)
    T.eq(message, "Code of player qqq11111 imported, values: 2. Values out of range, ignored: 4.")
    local v = b.ns.db.community.qqq11111.values["489"]
    T.eq(v.pw, nil)
    T.eq(v.pl[1], 25)
    T.eq(v.ta, nil)
    T.eq(v.d, nil)
    T.eq(v.hw, nil)
    T.eq(v.hl[2], 4)
    local values = { ["489"] = { pw = { 100, 1 } } }
    T.eq(select(2, Sh.Import(Sh.Encode(Data({ contributor = "fut11111", time = NOW + 2 * 3600, values = values })))),
        "Code dated in the future: check the date of the computer that made it.")
    T.ok(Sh.Import(Sh.Encode(Data({ contributor = "fut22222", time = NOW + 600, values = values }))),
        "a clock a few minutes ahead is accepted")
    T.eq(select(2, Sh.Import(Sh.Encode(Data({ contributor = "old11111", time = NOW - 121 * DAY, values = values })))),
        "Code too old (more than 120 days).")
    T.eq(select(2, Sh.Import(Sh.Encode(Data({ contributor = "bad11111", values = { ["489"] = { pw = { 999, 1 } } } })))),
        "No value in this code.")
    T.eq(select(2, Sh.Import(Sh.Encode(Data({ contributor = "bad22222", values = {} })))), "No value in this code.")
end)

T.test("your own code is refused", function()
    local a = Measured()
    local ok, message = a.ns.Share.Import(a.ns.Share.MakeCode())
    T.no(ok)
    T.eq(message, "This is your own code.")
    T.eq(a.ns.Share.ContributorCount(), 0)
end)

T.test("a new code of a contributor replaces the previous one", function()
    local b = Other()
    local Sh = b.ns.Share
    local function Code(t, pw)
        return Sh.Encode(Data({ time = t, contributor = "ccc33333", values = { ["489"] = { pw = { pw, 5 } } } }))
    end
    T.eq(select(2, Sh.Import(Code(NOW - 1000, 100))), "Code of player ccc33333 imported, values: 1.")
    T.eq(select(2, Sh.Import(Code(NOW, 120))),
        "Code of player ccc33333 imported (replaces their previous code), values: 1.")
    T.eq(Sh.ContributorCount(), 1, "counted once")
    T.eq(b.ns.db.community.ccc33333.values["489"].pw[1], 120)
    T.eq(b.ns.Stats.Points("489", "Warsong Gulch", "win", false), 120)
    local ok, message = Sh.Import(Code(NOW - 500, 90))
    T.no(ok)
    T.eq(message, "You already have a more recent code from player ccc33333.")
    T.eq(b.ns.db.community.ccc33333.values["489"].pw[1], 120)
end)

T.test("community values are combined, kept apart, can be turned off and cleared", function()
    local b = Other()
    local Sh, S = b.ns.Share, b.ns.Stats
    local function Add(id, values)
        T.ok(Sh.Import(Sh.Encode(Data({ contributor = id, values = { ["489"] = values } }))))
    end
    Add("aaa11111", { pw = { 100, 2 }, d = { 1000, 1 }, ta = { 300, 2 } })
    Add("bbb22222", { pw = { 110, 10 }, d = { 1300, 3 }, th = { 600, 2 } })
    Add("ccc33333", { pw = { 120, 1 } })
    local value, n, players = Sh.CommunityValue("489", "points", "win")
    T.eq(value, 110, "median weighted by the number of measures")
    T.eq(n, 13)
    T.eq(players, 3)
    T.eq(Sh.CommunityValue("489", "duration"), 1225, "mean weighted by the number of measures")
    T.eq(Sh.CommunityValue("489", "tag", "Alliance"), 300)
    T.eq(Sh.CommunityValue("489", "tag"), 300, "both factions")
    T.eq(Sh.CommunityValue("489", "points", "loss"), nil)
    T.eq(select(2, S.Points("489", "Warsong Gulch", "win", false)), "community")
    -- Your own measure comes first.
    table.insert(b.ns.db.matches, H.Match({ time = NOW - 100, key = "489", result = "win", gain = 95 }))
    S.Invalidate()
    local own, source = S.Points("489", "Warsong Gulch", "win", false)
    T.eq(own, 95)
    T.eq(source, "measured")
    T.eq(b.ns.db.community.aaa11111.values["489"].pw[1], 100, "kept apart from your statistics")
    -- Turned off.
    b.ns.db.settings.data.useCommunity = false
    S.Invalidate()
    T.eq(select(2, S.Duration("489")), "measured")
    T.no(select(2, S.QueueTime("489", "Alliance")) == "community")
    b.ns.db.settings.data.useCommunity = true
    T.eq(select(2, S.QueueTime("489", "Alliance")), "community")
    -- Cleared.
    Sh.Clear()
    T.eq(Sh.ContributorCount(), 0)
    T.eq(Sh.CommunityValue("489", "points", "win"), nil)
end)

T.test("several codes pasted at once, with other words", function()
    local b = Other()
    local Sh = b.ns.Share
    local one = Sh.Encode(Data({ contributor = "one11111", values = { ["489"] = { pw = { 100, 3 } } } }))
    local two = Sh.Encode(Data({ contributor = "two22222", values = { ["529"] = { pl = { 30, 2 } } } }))
    local messages = Sh.ImportText("My codes: " .. one .. "\nand " .. two .. ". Thanks!")
    T.eq(#messages, 2)
    T.eq(messages[2], "Code of player two22222 imported, values: 1.")
    T.eq(Sh.ContributorCount(), 2)
    T.eq(Sh.ImportText("hello there")[1], "No code found in the text.")
    T.eq(Sh.ImportText("XYZ1:abc")[1], "Not a Battle Ledger Forever code (it starts with BLF1:).")
    T.eq(Sh.ImportText("BLF7:abc.def")[1], "Code of a newer version (BLF7): update the add-on.")
    T.eq(#Sh.ImportText("   "), 0)
end)

T.test("the game's list and the instance may number a battleground differently", function()
    local b = Other()
    local Sh, S = b.ns.Share, b.ns.Stats
    -- The contributor knows that Warsong Gulch is instance 1191, listed as 489.
    T.ok(Sh.Import(Sh.Encode(Data({ values = { ["1191"] = { list = "489", pw = { 105, 3 } } } }))))
    T.eq(Sh.CommunityValue("489", "points", "win"), 105, "found by the list identifier")
    T.eq(S.Points("489", "Warsong Gulch", "win", false), 105)
    -- Another contributor only knew the list identifier.
    T.ok(Sh.Import(Sh.Encode(Data({ contributor = "lst11111", values = { ["529"] = { pl = { 28, 2 } } } }))))
    b.ns.db.bgAliases["529"] = "1192"
    T.eq(Sh.CommunityValue("1192", "points", "loss"), 28, "found under the list identifier")
    -- The player's own code gives the list identifier it knows.
    local w = Measured()
    w.ns.db.bgAliases["489"] = "1191"
    for _, m in ipairs(w.ns.db.matches) do
        if m.key == "489" then
            m.key = "1191"
        end
    end
    for _, q in ipairs(w.ns.db.queues) do
        if q.key == "489" then
            q.key = "1191"
        end
    end
    w.ns.Stats.Invalidate()
    local data = w.ns.Share.Decode(w.ns.Share.MakeCode())
    T.eq(data.values["1191"].list, "489")
    T.eq(data.values["489"], nil)
end)
