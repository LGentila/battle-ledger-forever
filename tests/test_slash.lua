-- Slash commands and the /blf check diagnostic.
local T, H = ...
local Mock = H.Mock

local NOW = Mock.DEFAULT_NOW

local function Played(count)
    local w = H.LoggedIn()
    w:Advance(5)
    for i = 1, count do
        w:PlayMatch("Warsong Gulch", 489, { points = 100, kills = i, result = i % 2 == 0 and "loss" or "win" })
    end
    w:ClearChat()
    return w
end

T.test("/blf and /battleledger open and close the window", function()
    local w = H.LoggedIn()
    w:Slash("/blf")
    T.ok(w.ns.UI.IsShown())
    w:Slash("/battleledger")
    T.no(w.ns.UI.IsShown())
    w:Slash("/BLF")
    T.ok(w.ns.UI.IsShown(), "any case")
end)

T.test("the key binding opens and closes the window", function()
    local w = H.LoggedIn()
    T.eq(w.env.BINDING_HEADER_BATTLELEDGERFOREVER, "Battle Ledger Forever")
    T.eq(w.env.BINDING_NAME_BATTLELEDGERFOREVER_TOGGLE, "Open or close the panel")
    local handle = assert(io.open(H.root .. "/Bindings.xml", "rb"))
    local xml = handle:read("*a")
    handle:close()
    local call = xml:match("<Binding name=[^>]*>%s*(.-)%s*</Binding>")
    T.eq(call, "BattleLedgerForever_OnAddonCompartmentClick()")
    w.env.BattleLedgerForever_OnAddonCompartmentClick()
    T.ok(w.ns.UI.IsShown())
    w.env.BattleLedgerForever_OnAddonCompartmentClick()
    T.no(w.ns.UI.IsShown())
end)

T.test("/blf help lists every command, and every command listed works", function()
    local w = H.LoggedIn()
    w:Slash("/blf help")
    local chat = w:ChatText()
    T.contains(chat, "Commands:")
    for _, command in ipairs({ "options", "stats", "log", "export", "share", "import", "cta", "forget", "reset",
        "attach", "auto", "check", "help" }) do
        T.contains(chat, "/blf " .. command, "help lists " .. command)
        w:ClearChat()
        w:Slash("/blf " .. command)
        T.notContains(w:ChatText(), "Unknown command", command)
    end
    w:ClearChat()
    w:Slash("/blf dance")
    T.contains(w:ChatText(), "Unknown command. Type /blf help for the list.")
end)

T.test("/blf options opens the options, after the combat if needed", function()
    local w = H.LoggedIn()
    w:Slash("/blf options")
    T.eq(w.openedOptions and w.openedOptions.name, "Battle Ledger Forever")
end)

T.test("/blf stats: rank, cap, best battleground and the points of each one", function()
    local w = Played(4)
    w:Slash("/blf stats")
    local chat = w:ChatText()
    T.contains(chat, "Rank 2, ")
    T.contains(chat, "points to rank 3.")
    T.contains(chat, "Weekly cap: ")
    T.contains(chat, "Warsong Gulch: win 100, loss 100")
    T.contains(chat, "Call to Arms: unknown.")
end)

T.test("/blf stats at the weekly cap and at the maximum rank", function()
    local w = H.World()
    w.state.rank.total = 6750
    w:Login()
    w:ClearChat()
    w:Slash("/blf stats")
    T.contains(w:ChatText(), "Weekly cap reached, reset in ")
    local max = H.World()
    max.state.rank.total = Mock.TotalForRank(14)
    max.state.rank.capLevel = 14
    max:Login()
    max:ClearChat()
    max:Slash("/blf stats")
    T.contains(max:ChatText(), "Rank 14, the maximum.")
end)

T.test("/blf log [n]: the last matches of the character", function()
    local w = H.LoggedIn()
    w:Slash("/blf log")
    T.contains(w:ChatText(), "No match recorded yet for this character.")
    w = Played(5)
    w:Slash("/blf log 3")
    local chat = w:ChatText()
    T.contains(chat, "Last matches of this character:")
    local _, lines = chat:gsub("Warsong Gulch, ", "")
    T.eq(lines, 3)
    w:ClearChat()
    w:Slash("/blf log")
    _, lines = w:ChatText():gsub("Warsong Gulch, ", "")
    T.eq(lines, 5, "10 by default, as many as there are")
    w:ClearChat()
    w:Slash("/blf log 0")
    _, lines = w:ChatText():gsub("Warsong Gulch, ", "")
    T.eq(lines, 1, "at least one")
end)

T.test("/blf export, /blf share and /blf import open their windows", function()
    local w = Played(2)
    w:Slash("/blf export")
    local export = w.env.BattleLedgerForeverExport
    T.ok(export:IsShown())
    T.contains(export.text, "[matches]")
    w:Slash("/blf share")
    local share = w.env.BattleLedgerForeverShare
    T.ok(share:IsShown())
    T.contains(share.codeText, "BLF1:")
    share:Hide()
    w:Slash("/blf import")
    T.ok(share:IsShown())
    T.ok(share.paste.edit and share.paste.edit:HasFocus() or w.env.BattleLedgerForeverSharePasteEdit:HasFocus(),
        "ready to paste")
end)

T.test("/blf cta: list, battleground by number or name, none, auto", function()
    local w = H.LoggedIn()
    w:Slash("/blf cta")
    local chat = w:ChatText()
    T.contains(chat, "Call to Arms: unknown.")
    T.contains(chat, "1. Warsong Gulch, 2. Arathi Basin")
    T.contains(chat, "/blf cta none")
    w:ClearChat()
    w:Slash("/blf cta 2")
    T.contains(w:ChatText(), "Arathi Basin is the Call to Arms battleground until the weekly reset.")
    T.eq(w.ns.BG.GetHoliday().name, "Arathi Basin")
    w:ClearChat()
    w:Slash("/blf cta  WARSONG ")
    T.contains(w:ChatText(), "Warsong Gulch is the Call to Arms battleground")
    w:ClearChat()
    w:Slash("/blf cta none")
    T.contains(w:ChatText(), "No Call to Arms until the weekly reset.")
    T.eq(w.ns.BG.GetHoliday(), nil)
    w:ClearChat()
    w:Slash("/blf cta auto")
    T.contains(w:ChatText(), "Call to Arms found automatically again")
    w:ClearChat()
    w:Slash("/blf cta Nowhere")
    T.contains(w:ChatText(), "Unknown battleground. Type /blf cta to see the list.")
end)

T.test("/blf cta compares names without capitals or accents", function()
    local w = H.World({ locale = "frFR" })
    w.state.battlegrounds[4].name = "Vall\195\169e d'Alterac"
    w:Login()
    w:ClearChat()
    w:Slash("/blf cta vallee d'alterac")
    T.contains(w:ChatText(), "Vall\195\169e d'Alterac est le BG de l'appel aux armes")
end)

T.test("/blf forget asks first, then forgets the measures and keeps the history", function()
    local w = Played(3)
    w:Slash("/blf forget")
    T.contains(w:ChatText(), "To confirm: /blf forget confirm")
    T.eq(w.ns.db.measuresFrom, nil)
    w:Slash("/blf forget confirm")
    T.ok(w.ns.db.measuresFrom)
    T.eq(#w.ns.db.matches, 3)
    T.contains(w:ChatText(), "Measures forgotten")
end)

T.test("/blf reset puts the windows and buttons back", function()
    local w = H.LoggedIn()
    w.ns.db.positions.main = { point = "TOPLEFT", x = 10, y = -10 }
    w.ns.db.settings.minimap.angle = 45
    w:Slash("/blf reset")
    T.eq(w.ns.db.positions.main, nil)
    T.eq(w.ns.db.settings.minimap.angle, 200)
    T.contains(w:ChatText(), "Windows and buttons put back in their default place.")
end)

T.test("/blf attach and /blf auto", function()
    local w = H.LoggedIn()
    w:Slash("/blf attach")
    T.contains(w:ChatText(), "Give a frame name, for example: /blf attach PVPRankFrame")
    w:ClearChat()
    w:Slash("/blf attach MissingFrame")
    T.contains(w:ChatText(), "No frame named \"MissingFrame\"")
    w.env.CreateFrame("Frame", "HonorFrame", w.env.UIParent)
    w:ClearChat()
    w:Slash("/blf attach HonorFrame")
    T.contains(w:ChatText(), "The panel and the button will go on HonorFrame.")
    T.eq(w.ns.db.settings.pvpButton.frame, "HonorFrame")
    w:ClearChat()
    w:Slash("/blf auto")
    T.contains(w:ChatText(), "Automatic detection of the PvP window again.")
    T.contains(w:ChatText(), "PvP window not detected yet")
    T.eq(w.ns.db.settings.pvpButton.frame, nil)
end)

T.test("/blf check: every section, no character name", function()
    local w = H.World()
    w.saved.BattleLedgerForeverDB = {
        version = 1,
        characters = {
            ["Ardan Stonebrook"] = { name = "Ardan", surname = "Stonebrook", kills = 500 },
        },
    }
    w:Login()
    w:Advance(5)
    w:Queue(1, "Warsong Gulch")
    w:Advance(60)
    w:QueuePop(1)
    w:Advance(5)
    w:QueueEnter(1, 489)
    w:Advance(1200)
    w:EndMatch(1, 1200, { points = 100, score = { killingBlows = 3, deaths = 2, honorGained = 240,
        honorableKills = 30, damageDone = 50000, healingDone = 1000 } })
    w:Advance(20)
    w:LeaveBG()
    w:QueueClearActive()
    w:Advance(30)
    w:Slash("/blf check")
    local window = w.env.BattleLedgerForeverCheck
    T.ok(window:IsShown())
    local text = window.text
    for _, section in ipairs({ "[functions]", "[events]", "[rank]", "[call to arms]", "[battlegrounds]",
        "[scoreboard]", "[measures]", "[data]", "[log]" }) do
        T.contains(text, section)
    end
    T.contains(text, "Battle Ledger Forever 1.0.0; game 1.60.1 (build 64321, Nov 20 2026); interface 16001")
    T.contains(text, "missing: ")
    T.contains(text, "GetBattlefieldTimeWaited=")
    T.contains(text, "rank 2/14")
    T.contains(text, "rank totals: 750,1650,2700")
    T.contains(text, "same as the built-in table")
    T.contains(text, "1. Warsong Gulch; list mapID 489")
    T.contains(text, "last read: read")
    T.contains(text, "damageDone")
    T.contains(text, "points 489 win lvl47: n=1 median=100")
    T.contains(text, "honor 489 win: n=1 median=240")
    T.contains(text, "matches 1; queues 1 (entered=1)")
    T.contains(text, "queue invitation slot 1")
    T.contains(text, "art: UI-Character-Info-General-BG=yes", "the brown of the window, from the game")
    for _, name in ipairs({ "Testchar", "Brightwood", "Ardan", "Stonebrook" }) do
        T.notContains(text, name, "no character name")
    end
    T.notContains(text, "|", "no character the game would read as a code")
    T.ok(window.edit:HasFocus(), "selected, ready for Ctrl+C")
end)

T.test("/blf check with hidden values and missing functions", function()
    local w = H.World()
    w:Login()
    w:SetSecret("rank", true)
    w.env.FlashClientIcon = nil
    w.env.GetBattlefieldPortExpiration = nil
    w:Slash("/blf check")
    local text = w.env.BattleLedgerForeverCheck.text
    T.contains(text, "rank: hidden (secret values)")
    T.contains(text, "last known: rank 2")
    T.contains(text, "FlashClientIcon")
    T.contains(text, "GetBattlefieldPortExpiration")
end)

T.test("the log keeps the last 200 lines, oldest first", function()
    local w = H.LoggedIn()
    for i = 1, 250 do
        w.ns.Log("test", "line %d", i)
    end
    local lines = w.ns.LogLines()
    T.eq(#lines, 200)
    T.contains(lines[1], "test line 51")
    T.contains(lines[200], "test line 250")
    w:Reload()
    T.eq(#w.ns.LogLines(), 200, "kept in the saved variables")
    T.ok(NOW > 0)
end)
