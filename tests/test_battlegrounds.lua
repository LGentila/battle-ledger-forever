-- Battleground list, keys, and the Call to Arms.
local T, H = ...

local function Keys(list)
    local keys = {}
    for _, bg in ipairs(list) do
        table.insert(keys, bg.key)
    end
    return table.concat(keys, ",")
end

T.test("the list comes from the game", function()
    local w = H.LoggedIn()
    local shown, all = w.ns.BG.List()
    -- Darkspear Islands: the list says 2900, the built-in values know its
    -- instance (2997): a battleground never played already has its key.
    T.eq(Keys(all), "489,529,2997,30")
    T.eq(all[3].listMapID, 2900)
    T.eq(Keys(shown), "489,529,2997", "battlegrounds the character cannot enter are left out")
    T.eq(all[1].name, "Warsong Gulch")
    T.ok(all[1].seed, "built-in values found by name")
    T.eq(all[4].canEnter, false)
    -- Random and training battlegrounds are not real battlegrounds.
    table.insert(w.state.battlegrounds, { name = "Random Battleground", mapID = 1, isRandom = true })
    all = select(2, w.ns.BG.List())
    T.eq(#all, 4)
end)

T.test("a battleground never played has its name under the key it leads to", function()
    local w = H.LoggedIn()
    local BG = w.ns.BG
    T.eq(BG.Name("2997"), "Darkspear Islands", "the key of the built-in values")
    T.eq(BG.Name("2900"), "Darkspear Islands", "the identifier of the game's list")
    T.eq(BG.Name("12345"), "12345", "a key nobody knows stays as it is")
end)

T.test("a battleground played once gets its instance key", function()
    local w = H.LoggedIn()
    w:PlayMatch("Warsong Gulch", 1191, { points = 100 })
    local ns = w.ns
    T.eq(ns.db.matches[1].key, "1191", "the instance identifier is the key")
    T.eq(ns.db.bgAliases["489"], "1191", "the list's identifier is linked to it")
    local _, all = ns.BG.List()
    T.eq(Keys(all), "1191,529,2997,30")
    T.eq(ns.BG.Name("1191"), "Warsong Gulch")
end)

T.test("without an instance identifier the name is the key", function()
    local w = H.LoggedIn()
    w:PlayMatch("Warsong Gulch", nil, { points = 100 })
    T.eq(w.ns.db.matches[1].key, "489", "found in the list by its name")
    w.state.battlegrounds = {}
    local key = w.ns.BG.InstanceKey(nil, "Eye of the Storm")
    T.eq(key, "name:Eye of the Storm")
    T.eq(w.ns.BG.Name("name:Eye of the Storm"), "Eye of the Storm")
end)

T.test("battlegrounds typed by the player", function()
    local w = H.LoggedIn()
    local BG = w.ns.BG
    T.eq(BG.FindByArg("warsong").key, "489")
    T.eq(BG.FindByArg("2").key, "529")
    T.eq(BG.FindByArg("DARKSPEAR").key, "2997")
    T.eq(BG.FindByArg("nothing"), nil)
    T.eq(BG.FindByArg(""), nil)
    w.state.battlegrounds[3].name = "\195\142les des Sombrelances"
    T.eq(BG.FindByArg("iles des sombre").key, "2997", "accents ignored")
end)

T.test("Call to Arms found in the calendar", function()
    local w = H.World()
    w:AddCalendarHoliday("Call to Arms: Arathi Basin", "2026-12-04", "2026-12-09")
    w:Login()
    local ns = w.ns
    T.no(ns.BG.IsHolidayKnown(), "not known before the calendar is loaded")
    w:Advance(5)
    local holiday, source = ns.BG.GetHoliday()
    T.eq(holiday.key, "529")
    T.eq(source, "calendar")
    T.ok(ns.BG.IsHolidayKnown())
end)

T.test("Call to Arms in a French client", function()
    local w = H.World({ locale = "frFR" })
    w.state.battlegrounds = {
        { name = "Goulet des Chanteguerres", mapID = 489 },
        { name = "Bassin d'Arathi", mapID = 529 },
        { name = "\195\142les des Sombrelances", mapID = 2900 },
    }
    w:AddCalendarHoliday("Appel aux armes : goulet des Chanteguerres", "2026-12-04", "2026-12-09")
    w:Login()
    w:Advance(5)
    local holiday = w.ns.BG.GetHoliday()
    T.eq(holiday.key, "489")
    T.eq(w.ns.BG.SourceText("calendar"), "trouvé dans le calendrier")
end)

T.test("first and last days of a holiday follow its hours", function()
    local w = H.World()
    w:AddCalendarHoliday("Call to Arms: Arathi Basin", "2026-12-08", "2026-12-15", { startHour = 18 })
    w:Login()
    w:Advance(5)
    T.eq(w.ns.BG.GetHoliday(), nil, "starts at 18:00")
    w:Advance(4 * 3600) -- 18:00
    w.ns.BG.Rescan()
    T.eq(w.ns.BG.GetHoliday().key, "529")
    local w2 = H.World()
    w2:AddCalendarHoliday("Call to Arms: Arathi Basin", "2026-12-01", "2026-12-08", { endHour = 6 })
    w2:Login()
    w2:Advance(5)
    T.eq(w2.ns.BG.GetHoliday(), nil, "ended at 06:00")
    T.ok(w2.ns.BG.IsHolidayKnown(), "the calendar was read: known, none")
end)

T.test("the game's flag is used if it is ever filled", function()
    local w = H.World()
    w.state.battlegrounds[2].isHoliday = true
    w:Login()
    local holiday, source = w.ns.BG.GetHoliday()
    T.eq(holiday.key, "529")
    T.eq(source, "game")
    T.eq(w.ns.BG.GameFlags(select(2, w.ns.BG.List())), "Arathi Basin")
end)

T.test("set by hand until the weekly reset", function()
    local w = H.World()
    w:AddCalendarHoliday("Call to Arms: Arathi Basin", "2026-12-04", "2026-12-20")
    w:Login()
    w:Advance(5)
    local BG = w.ns.BG
    local result, bg = BG.SetOverride("warsong")
    T.eq(result, "set")
    T.eq(bg.key, "489")
    local holiday, source = BG.GetHoliday()
    T.eq(holiday.key, "489")
    T.eq(source, "manual")
    T.eq(BG.SetOverride("none"), "none")
    holiday, source = BG.GetHoliday()
    T.eq(holiday, nil)
    T.eq(source, "manual")
    T.eq(BG.SetOverride("unknown place"), nil)
    BG.SetOverride("warsong")
    w:Advance(17 * 3600 + 60) -- weekly reset
    BG.Rescan()
    holiday, source = BG.GetHoliday()
    T.eq(holiday.key, "529", "the manual setting expired")
    T.eq(source, "calendar")
    BG.SetOverride("none")
    T.eq(BG.SetOverride("auto"), "auto")
    T.eq(select(2, BG.GetHoliday()), "calendar")
end)

T.test("the calendar is read after leaving a battleground", function()
    local w = H.World()
    w.state.calendar.autoLoad = false
    w:AddCalendarHoliday("Call to Arms: Warsong Gulch", "2026-12-04", "2026-12-09")
    w:Login()
    w:EnterBG("Arathi Basin", 529)
    w.state.calendar.loaded = true
    w:Fire("CALENDAR_UPDATE_EVENT_LIST")
    T.eq(w.ns.BG.GetHoliday(), nil, "not read inside")
    T.ok(w.ns.BG.scanAfterLeaving)
    w:LeaveBG()
    T.eq(w.ns.BG.GetHoliday().key, "489")
end)
