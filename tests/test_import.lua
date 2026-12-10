-- Taking the data of Honorable Kills Forever (HKF) and Rank Points Forever (RPF).
local T, H = ...
local Mock = H.Mock

local DAY = 86400
local WEEK = 7 * DAY
local NOW = Mock.DEFAULT_NOW
local W0 = 1796799600 -- key of the current week in the simulation

-- A world where HKF and RPF are enabled, with the data of the test files
-- (or the given tables; false: the add-on is not enabled).
local function WithSources(opts)
    opts = opts or {}
    local w = H.World(opts)
    if opts.hkf ~= false then
        w.saved.HonorableKillsForeverDB = opts.hkf or H.Fixture("hkf")
        w.state.addons.HonorableKillsForever = { title = "Honorable Kills Forever", version = "2.1.0", loaded = true }
    end
    if opts.rpf ~= false then
        w.saved.RankPointsForeverDB = opts.rpf or H.Fixture("rpf")
        w.state.addons.RankPointsForever = { title = "Rank Points Forever", version = "1.1.0", loaded = true }
    end
    return w
end

local function Login(w)
    return w:Login({ loadedBefore = { "HonorableKillsForever", "RankPointsForever" } })
end

local function CountByChar(matches)
    local counts = {}
    for _, m in ipairs(matches) do
        counts[m.char] = (counts[m.char] or 0) + 1
    end
    return counts
end

local function SetPlayer(w, name, surname, class, faction, level)
    local p = w.state.player
    p.name, p.surname, p.class, p.faction, p.level = name, surname, class, faction, level
end

T.test("everything is taken at the first launch", function()
    local w = WithSources()
    local ns = Login(w)
    local db = ns.db

    -- Honorable Kills Forever
    T.eq(db.imports.hkf.characters, 7)
    T.eq(db.imports.hkf.days, 9)
    T.eq(db.imports.hkf.version, "2.1.0")
    local ardan = db.characters["Ardan Stonebrook"]
    T.eq(ardan.kills, 3400)
    T.eq(ardan.days["2026-12-06"], 90)
    T.eq(ardan.class, "MAGE")
    T.eq(ardan.surname, "Stonebrook")
    T.ok(db.characters["Brisa Vale"].ignored, "ignored characters stay ignored")
    local me = db.characters["Testchar Brightwood"]
    T.eq(me.days["2026-12-05"], 40)
    T.eq(me.kills, 1200, "the game's lifetime count")
    T.eq(db.positions.HonorableKillsForeverScreen, nil, "positions are not taken")

    -- Rank Points Forever
    local rpf = db.imports.rpf
    T.eq(rpf.matches, 13)
    T.eq(rpf.duplicates, 0)
    T.eq(rpf.weeks, 4)
    T.eq(rpf.pending, 5)
    T.eq(rpf.version, "1.1.0")
    T.eq(rpf.dbVersion, 2)
    T.eq(#db.matches, 13)
    local byChar = CountByChar(db.matches)
    T.eq(byChar["Testchar Brightwood"], 7, "two RPF numbers, one character")
    T.eq(byChar["Ardan Stonebrook"], 1, "the only character with this first name")
    T.eq(byChar["rpf:Delia"], 2, "not known yet: waits")
    T.eq(byChar["rpf:Elan"], 3, "two characters named Elan: waits")
    T.eq(db.imports.pendingRpf.Delia, 2)
    T.eq(db.imports.pendingRpf.Elan, 3)
    for i = 2, #db.matches do
        T.ok(db.matches[i - 1].time <= db.matches[i].time, "oldest first")
    end

    -- A match migrated from RPF 1.0: few fields.
    local first = db.matches[1]
    T.eq(first.key, "489", "the name key is replaced by the battleground's key")
    T.ok(first.migrated)
    T.eq(first.cta, nil, "false becomes nil")
    T.eq(first.gain, 80)
    T.eq(first.imported, "rpf")
    T.eq(first.day, "2026-11-08")
    -- A full match.
    local full = db.matches[7]
    T.eq(full.time, NOW - 2 * DAY)
    T.eq(full.cta, true)
    T.eq(full.ctaBG, "Warsong Gulch")
    T.eq(full.honor, 260)
    T.eq(full.hk, 14)
    T.eq(full.faction, "Alliance")
    T.eq(full.week, W0)
    T.eq(full.build, "1.60.1.64321")
    T.ok(db.matches[13].capped)
    T.eq(db.bgNames["2997"], "Darkspear Islands")

    -- Weeks, the Call to Arms set by hand, the date of /rpf forget.
    T.eq(db.weeks[W0].capRank, 6)
    T.eq(db.weeks[W0].prevCapRank, 5, "the cap of the previous week is added")
    T.eq(db.weeks[W0].calendar, "Call to Arms: Warsong Gulch;Darkmoon Faire")
    T.eq(db.weeks[W0 - 3 * WEEK].cta, "Arathi Basin")
    local holiday, source = ns.BG.GetHoliday()
    T.eq(holiday.key, "489")
    T.eq(source, "manual")
    T.eq(db.measuresFrom, NOW - 25 * DAY)

    -- The imported matches are measures (the migrated ones are older than /rpf forget).
    local value, src, count = ns.Stats.Points("489", "Warsong Gulch", "win", false)
    T.eq(src, "measured")
    T.eq(value, 100)
    T.eq(count, 3)

    -- The summary is written once the chat is ready.
    T.notContains(w:ChatText(), "Rank Points Forever")
    w:Advance(4)
    local chat = w:ChatText()
    T.contains(chat, "Data taken from Honorable Kills Forever: 7 characters, 9 days of honorable kills.")
    T.contains(chat, "Data taken from Rank Points Forever: 13 matches (0 already there), 4 weeks.")
    T.contains(chat, "Matches waiting for their character to log in once: 2.")
    T.contains(chat, "Matches whose character cannot be told from another one with the same first name: 3.")
    T.contains(chat, "You can now disable Rank Points Forever")
    T.contains(chat, "Honorable Kills Forever can stay enabled")
end)

T.test("an import run again counts nothing twice", function()
    local w = WithSources()
    local ns = Login(w)
    local db = ns.db
    local count = #db.matches
    local kills = db.characters["Ardan Stonebrook"].kills
    w:Advance(4)
    w:ClearChat()
    ns.Import.RunNow()
    T.eq(#db.matches, count)
    T.eq(db.imports.rpf.matches, 0)
    T.eq(db.imports.rpf.duplicates, 13)
    T.eq(db.characters["Ardan Stonebrook"].kills, kills)
    T.eq(db.characters["Ardan Stonebrook"].days["2026-12-06"], 90)
    T.contains(w:ChatText(), "0 matches (13 already there)")
    -- At the next login, nothing is taken by itself.
    w:ClearChat()
    w:Relog()
    w:Advance(5)
    T.notContains(w:ChatText(), "Data taken")
    T.eq(#w.ns.db.matches, count)
end)

T.test("a match recorded by both add-ons is counted once", function()
    local w = H.World()
    local ns = w:Login()
    w:PlayMatch("Warsong Gulch", 489, { points = 100 })
    local own = ns.db.matches[1]
    T.ok(own and own.start, "recorded by Battle Ledger Forever")
    w.env.RankPointsForeverDB = {
        version = 2,
        characters = { ["Testchar-"] = { id = 1 } },
        matches = {
            -- The same match, finished later by RPF: the same start.
            { time = own.time + 9, start = own.start + 1, char = 1, bg = "Warsong Gulch", key = "489",
                result = "win", gain = 100 },
            -- Another battleground at the same time.
            { time = own.time, start = own.start, char = 1, bg = "Arathi Basin", key = "529", result = "loss",
                gain = 25 },
            -- Migrated matches (no start): the end time decides.
            { time = own.time - 4000, char = 1, bg = "Warsong Gulch", key = "489", result = "win", gain = 90,
                migrated = true },
            { time = own.time - 3996, char = 1, bg = "Warsong Gulch", key = "489", result = "win", gain = 90,
                migrated = true },
            { time = own.time - 3990, char = 1, bg = "Warsong Gulch", key = "489", result = "win", gain = 90,
                migrated = true },
        },
    }
    ns.Import.Run(true)
    T.eq(ns.db.imports.rpf.matches, 3)
    T.eq(ns.db.imports.rpf.duplicates, 2)
    T.eq(#ns.db.matches, 4)
    for _, m in ipairs(ns.db.matches) do
        T.eq(m.char, "Testchar Brightwood")
    end
end)

T.test("a first name shared by two characters: faction and level decide", function()
    local w = WithSources()
    Login(w)
    -- Elan Mossgrove (Horde) logs in: the Alliance match can only be the
    -- other Elan's; the other Elan's faction is not known yet for the rest.
    SetPlayer(w, "Elan", "Mossgrove", "DRUID", "Horde", 25)
    w:Relog()
    local byChar = CountByChar(w.ns.db.matches)
    T.eq(byChar["rpf:Elan"], 2)
    T.eq(byChar["Elan Ridgewell"], 1, "the Alliance match at level 58")
    -- Then Elan Ridgewell (Alliance): the Horde match is Elan Mossgrove's.
    SetPlayer(w, "Elan", "Ridgewell", "HUNTER", "Alliance", 60)
    w:ClearChat()
    w:Relog()
    local ns = w.ns
    byChar = CountByChar(ns.db.matches)
    T.eq(byChar["Elan Mossgrove"], 1, "the Horde match")
    T.eq(byChar["Elan Ridgewell"], 1)
    T.eq(byChar["rpf:Elan"], 1, "no faction, a level both had: still waiting")
    T.eq(ns.db.imports.pendingRpf.Elan, 1)
    w:Advance(4)
    T.contains(w:ChatText(), "Matches of Rank Points Forever linked to their character: 1.")
    -- What is left is shown as "Elan (RPF)".
    T.eq(ns.CharacterName("rpf:Elan"), "Elan (RPF)")
    local found = false
    for _, row in ipairs(ns.Stats.CharacterRows(true)) do
        if row.key == "rpf:Elan" then
            found = true
        end
    end
    T.ok(found, "listed in the Characters tab")
end)

-- A fighter and a bank character with the same first name, as Rank Points
-- Forever saw them: one first name, before and after the realm hotfix.
local function SharedFirstName()
    local hkf = {
        characters = {
            ["Maren Ashdown"] = { name = "Maren", surname = "Ashdown", realm = "", class = "DRUID", kills = 2309,
                days = { ["2026-12-05"] = 60, ["2026-12-07"] = 45 } },
            ["Maren Coldbrook"] = { name = "Maren", surname = "Coldbrook", realm = "", class = "WARRIOR", kills = 0,
                ignored = true },
        },
    }
    local matches = {}
    for i = 1, 6 do
        matches[i] = {
            time = NOW - i * DAY, start = NOW - i * DAY - 1300, char = i <= 2 and 1 or 2, bg = "Warsong Gulch",
            key = "489", map = 489, result = i % 2 == 0 and "loss" or "win", gain = i % 2 == 0 and 25 or 100,
            faction = "Horde", level = 59, hk = 10 + i, honor = 200,
        }
    end
    local rpf = {
        version = 2,
        characters = { ["Maren-CAMWOW EU5 Realm 8 PvP"] = { id = 1 }, ["Maren-"] = { id = 2 } },
        nextCharacterId = 2,
        matches = matches,
    }
    return hkf, rpf
end

T.test("a first name shared with a bank character: the fighter gets the matches", function()
    local hkf, rpf = SharedFirstName()
    local w = WithSources({ hkf = hkf, rpf = rpf })
    SetPlayer(w, "Maren", "Ashdown", "DRUID", "Horde", 60)
    w.state.pvp.lifetime = 2400
    Login(w)
    local db = w.ns.db
    -- Lifetime kills never go down: 0 kills cannot have played a match with kills.
    T.eq(CountByChar(db.matches)["Maren Ashdown"], 6)
    T.eq(db.imports.pendingRpf, nil)
    w:Advance(4)
    local chat = w:ChatText()
    T.contains(chat, "Data taken from Rank Points Forever: 6 matches (0 already there), 0 weeks.")
    T.notContains(chat, "waiting")
    T.notContains(chat, "cannot be told")
end)

-- What the first build of 1.0.0 left: the bank character without its count
-- of 0 kills, and the matches waiting under the first name.
local function FirstBuildData(rpf)
    local db = {
        version = 1,
        characters = {
            ["Maren Ashdown"] = { name = "Maren", surname = "Ashdown", realm = "", class = "DRUID", kills = 2309 },
            ["Maren Coldbrook"] = { name = "Maren", surname = "Coldbrook", realm = "", class = "WARRIOR",
                ignored = true },
        },
        matches = {},
        imports = { hkf = { time = NOW - DAY, characters = 2, days = 2 },
            rpf = { time = NOW - DAY, matches = 6, duplicates = 0, weeks = 0, pending = 6 },
            pendingRpf = { Maren = 6 } },
    }
    for i = 6, 1, -1 do
        local m = rpf.matches[i]
        table.insert(db.matches, {
            time = m.time, start = m.start, char = "rpf:Maren", key = m.key, result = m.result, gain = m.gain,
            faction = m.faction, level = m.level, hk = m.hk, imported = "rpf",
        })
    end
    return db
end

T.test("matches left waiting by the first build are linked at the next login", function()
    local hkf, rpf = SharedFirstName()
    local w = WithSources({ hkf = hkf, rpf = rpf })
    SetPlayer(w, "Maren", "Ashdown", "DRUID", "Horde", 60)
    w.saved.BattleLedgerForeverDB = FirstBuildData(rpf)
    w.state.pvp.lifetime = 2400
    Login(w)
    local db = w.ns.db
    T.eq(db.characters["Maren Coldbrook"].kills, 0, "count taken again from HKF")
    T.eq(CountByChar(db.matches)["Maren Ashdown"], 6)
    T.eq(db.imports.pendingRpf, nil)
    T.eq(#db.matches, 6, "nothing taken twice")
    w:Advance(4)
    local chat = w:ChatText()
    T.contains(chat, "Matches of Rank Points Forever linked to their character: 6.")
    T.notContains(chat, "Data taken from", "no new import")
    T.eq(hkf.characters["Maren Coldbrook"].kills, 0, "HKF unchanged")
end)

T.test("first build data, HKF disabled: the bank character's first login decides", function()
    local hkf, rpf = SharedFirstName()
    local w = WithSources({ hkf = false, rpf = false })
    SetPlayer(w, "Maren", "Ashdown", "DRUID", "Horde", 60)
    w.saved.BattleLedgerForeverDB = FirstBuildData(rpf)
    w.state.pvp.lifetime = 2400
    Login(w)
    local ns = w.ns
    T.eq(select(2, ns.Import.PendingParts()), 6, "nothing tells them apart yet")
    T.eq(CountByChar(ns.db.matches)["rpf:Maren"], 6)
    SetPlayer(w, "Maren", "Coldbrook", "WARRIOR", "Horde", 60)
    w.state.pvp.lifetime = 0
    w:ClearChat()
    w:Relog()
    local db = w.ns.db
    T.eq(db.characters["Maren Coldbrook"].kills, 0)
    T.eq(CountByChar(db.matches)["Maren Ashdown"], 6)
    T.eq(db.imports.pendingRpf, nil)
    w:Advance(4)
    T.contains(w:ChatText(), "Matches of Rank Points Forever linked to their character: 6.")
    T.eq(hkf.characters["Maren Coldbrook"].kills, 0)
end)

T.test("two fighters with the same first name: the matches stay apart, said as such", function()
    local w = WithSources()
    Login(w)
    local ns = w.ns
    local waiting, shared = ns.Import.PendingParts()
    T.eq(waiting, 2, "Delia: not known yet")
    T.eq(shared, 3, "Elan: two characters, both with kills")
    ns.UI.ShowTab("characters")
    local page = ns.UI.Page("characters")
    local row
    for _, r in ipairs(page.list.rows) do
        if r.item and r.item.key == "rpf:Elan" then
            row = r
        end
    end
    T.ok(row, "Elan (RPF) is listed")
    w:Hover(row)
    T.contains(w:TooltipText(), "several of your characters have this first name")
    ns.UI.ShowTab("summary")
    T.contains(w:VisibleText(ns.UI.Page("summary").welcome), "cannot be told from another one with the same first name: 3")
    w:Slash("/blf check")
    T.contains(w.env.BattleLedgerForeverCheck.text,
        "matches waiting for their character (RPF): 2; first name shared by several characters: 3")
end)

T.test("a character not known yet gets its matches at its first login", function()
    local w = WithSources()
    Login(w)
    SetPlayer(w, "Delia", "Fernhollow", "PALADIN", "Horde", 52)
    w:ClearChat()
    w:Relog()
    local db = w.ns.db
    local byChar = CountByChar(db.matches)
    T.eq(byChar["Delia Fernhollow"], 2)
    T.eq(byChar["rpf:Delia"], nil)
    T.eq(db.imports.pendingRpf.Delia, nil)
    T.eq(db.imports.pendingRpf.Elan, 3)
    T.ok(db.charIds["Delia Fernhollow"], "numbered for the export")
    w:Advance(4)
    T.contains(w:ChatText(), "Matches of Rank Points Forever linked to their character: 2.")
end)

T.test("matches of Rank Points Forever 1.0 have few fields", function()
    -- Never migrated: the history of version 1, with its names learned.
    local w = WithSources({ hkf = false, rpf = {
        learned = { ["529"] = { name = "Arathi Basin" } },
        characters = {
            ["Testchar-CAMWOW EU5 Realm 8 PvP"] = { history = {
                { time = NOW - 40 * DAY, name = "Arathi Basin", result = "loss", holiday = true, gain = 30,
                    capped = false },
                { time = NOW - 39 * DAY, name = "Warsong Gulch", result = "win", gain = 90 },
                { time = NOW - 38 * DAY, name = "Warsong Gulch", result = "strange", gain = -5 },
            } },
        },
    } })
    local ns = Login(w)
    local db = ns.db
    T.eq(#db.matches, 3)
    local m = db.matches[1]
    T.eq(m.char, "Testchar Brightwood", "linked by first name at login")
    T.eq(m.key, "529")
    T.eq(m.cta, true)
    T.eq(m.gain, 30)
    T.ok(m.migrated)
    T.eq(db.matches[2].key, "489", "found in the game's list")
    T.eq(db.matches[3].result, "unknown")
    T.eq(db.matches[3].gain, nil, "a negative gain is not a gain")
    -- The statistics work with these records.
    local view = ns.Stats.RankView()
    T.ok(view and view.rows)
    local stats = ns.Stats.BattlegroundStats({ period = "all" })
    T.eq(stats.total.matches, 3)
end)

T.test("empty, broken or missing data of Rank Points Forever", function()
    local w = WithSources({ hkf = false, rpf = {} })
    local ns = Login(w)
    T.eq(#ns.db.matches, 0)
    T.eq(ns.db.imports.rpf.matches, 0)
    T.eq(ns.db.imports.hkf, nil)

    local broken = WithSources({ hkf = { characters = { [1] = "x", Bad = 5, ["Ok Name"] = { kills = "12" } } },
        rpf = {
            characters = "nothing",
            matches = { "x", { time = "noon" }, { time = NOW - DAY, char = 9, result = "weird", bg = "Arathi Basin" },
                { time = NOW - DAY, char = 9 } },
            weeks = { foo = 1, [W0] = "bar" },
            holiday = { name = "Warsong Gulch", expires = NOW - 10 },
        } })
    local ns2 = Login(broken)
    T.eq(#ns2.db.matches, 1, "only the match that can be read")
    T.eq(ns2.db.matches[1].result, "unknown")
    T.eq(ns2.db.matches[1].char, "rpf:#9")
    T.eq(ns2.db.matches[1].key, "529")
    T.eq(ns2.db.ctaOverride, nil, "an expired setting is not taken")
    T.eq(ns2.db.characters["Ok Name"].kills, 12)

    local missing = H.World()
    local ns3 = missing:Login()
    T.eq(ns3.db.imports.rpf, nil)
    T.eq(ns3.db.imports.hkf, nil)
    ns3.Import.RunNow()
    local chat = missing:ChatText()
    T.contains(chat, "Rank Points Forever is not enabled: enable it for one session to take its data.")
    T.contains(chat, "Honorable Kills Forever is not enabled")
    T.contains(ns3.Import.StatusText("rpf"), "Rank Points Forever: not taken yet")
    T.contains(ns3.Import.StatusText("hkf"), "Honorable Kills Forever is not enabled")
    T.contains(ns.Import.StatusText("rpf"), "Rank Points Forever: taken on")
end)

T.test("old keys of Honorable Kills Forever merge when the character logs in", function()
    local w = WithSources({ rpf = false })
    Login(w)
    local db = w.ns.db
    T.ok(db.characters["Corvin-CAMWOW EU5 Realm 8 PvP"], "kept as HKF has it")
    T.ok(db.characters["Corvin"])
    SetPlayer(w, "Corvin", "Ashdown", "ROGUE", "Alliance", 40)
    w.state.pvp.lifetime = 860
    w:Relog()
    db = w.ns.db
    T.eq(db.characters["Corvin-CAMWOW EU5 Realm 8 PvP"], nil)
    T.eq(db.characters["Corvin"], nil)
    local corvin = db.characters["Corvin Ashdown"]
    T.eq(corvin.kills, 860)
    T.eq(corvin.days["2026-11-15"], 30)
    T.eq(corvin.days["2026-11-18"], 9, "the highest count of the day")
    T.eq(corvin.days["2026-11-25"], 20)
    T.eq(corvin.class, "ROGUE")
end)

T.test("the data of the other add-ons is never changed", function()
    local w = WithSources()
    local ns = Login(w)
    ns.Import.RunNow()
    w:Advance(5)
    T.ok(Mock.DeepEqual(w.env.HonorableKillsForeverDB, H.Fixture("hkf")), "HKF unchanged")
    T.ok(Mock.DeepEqual(w.env.RankPointsForeverDB, H.Fixture("rpf")), "RPF unchanged")
    -- The imported values are copies.
    ns.db.matches[5].gain = 999
    ns.db.characters["Ardan Stonebrook"].days["2026-12-06"] = 1
    ns.db.weeks[W0].cta = "changed"
    T.ok(Mock.DeepEqual(w.env.HonorableKillsForeverDB, H.Fixture("hkf")), "HKF still unchanged")
    T.ok(Mock.DeepEqual(w.env.RankPointsForeverDB, H.Fixture("rpf")), "RPF still unchanged")
end)

T.test("the data of the other add-ons is read only when Battle Ledger Forever loads", function()
    local w = H.World()
    local sources = { HonorableKillsForeverDB = H.Fixture("hkf"), RankPointsForeverDB = H.Fixture("rpf") }
    local allowed, early = false, {}
    w.beforeLoad = function(env)
        setmetatable(env, { __index = function(_, k)
            if sources[k] then
                if not allowed then
                    table.insert(early, k)
                end
                return sources[k]
            end
        end })
    end
    w:LoadAddon()
    w:Fire("ADDON_LOADED", "HonorableKillsForever")
    w:Fire("ADDON_LOADED", "RankPointsForever")
    T.eq(#early, 0, "not read before")
    allowed = true
    w:Fire("ADDON_LOADED", "BattleLedgerForever")
    T.ok(w.ns.db.imports.hkf and w.ns.db.imports.rpf, "read at that moment")
    w:Fire("PLAYER_LOGIN")
    w:Fire("PLAYER_ENTERING_WORLD", true, false)
    w:Advance(5)
    T.eq(CountByChar(w.ns.db.matches)["Testchar Brightwood"], 7)
end)

T.test("matches saved under a name move to the battleground's key once it is known", function()
    local w = WithSources({ hkf = false, rpf = {
        characters = { ["Testchar-"] = { id = 1 } },
        matches = {
            { time = NOW - DAY, char = 1, bg = "Eye of the Storm", key = "name:Eye of the Storm", result = "win",
                gain = 100, migrated = true },
        },
    } })
    local ns = Login(w)
    T.eq(ns.db.matches[1].key, "name:Eye of the Storm", "not in the game's list")
    w:PlayMatch("Eye of the Storm", 566, { points = 100 })
    T.eq(ns.db.matches[1].key, "566")
    T.eq(ns.db.matches[2].key, "566")
end)
