-- The windows: main window and its six tabs, counter, buttons, alerts,
-- options. Every text drawn is checked against the rules of the game's font.
local T, H = ...
local Mock = H.Mock

local NOW = Mock.DEFAULT_NOW
local TABS = { "overview", "ranks", "battlegrounds", "history", "kills", "characters" }

-- No "~", no character above U+00FF, no "|" outside color and texture codes.
local function CheckGameText(text, where)
    text = tostring(text or "")
    T.no(text:find("~", 1, true), where .. ": '~' in " .. text)
    T.no(text:find("[\196-\244]"), where .. ": character above U+00FF in " .. text)
    local stripped = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
    T.no(stripped:find("|", 1, true), where .. ": stray '|' in " .. text)
end

-- Every line of the last tooltip, left and right texts apart.
local function CheckTip(w, where)
    T.ok(w.tooltip and #w.tooltip.lines > 0, where .. ": a tooltip")
    for _, line in ipairs(w.tooltip.lines) do
        CheckGameText(line.left, where)
        CheckGameText(line.right, where)
    end
end

-- A button shown, by its text (its own, or the font string it was given).
local function Find(w, root, text)
    for _, f in ipairs(w:Descendants(root)) do
        local own = f.GetText and f:GetText()
        local label = type(f.text) == "table" and f.text.GetText and f.text:GetText()
        if f:IsShown() and (own == text or label == text) then
            return f
        end
    end
    return nil
end

local function WithMatches(count, opts)
    local w = H.World(opts)
    w:Login(opts)
    local db = w.ns.db
    for _, m in ipairs(H.ManyMatches(count, NOW - count * 1800 - 3600)) do
        table.insert(db.matches, m)
    end
    w.ns.Stats.Invalidate()
    return w
end

local function ShowEveryTab(w, label)
    local UI = w.ns.UI
    for _, id in ipairs(TABS) do
        UI.ShowTab(id)
        T.eq(UI.CurrentTab(), id)
        T.ok(UI.Page(id):IsShown(), id .. " shown")
        CheckGameText(w:VisibleText(UI.frame), label .. ", tab " .. id)
        T.noErrors(w)
    end
end

T.test("the window opens with /blf, closes with Escape and keeps its tab", function()
    local w = H.LoggedIn()
    local UI = w.ns.UI
    T.no(UI.IsShown())
    UI.Toggle()
    T.ok(UI.IsShown())
    T.eq(UI.CurrentTab(), "overview")
    local special = false
    for _, name in ipairs(w.env.UISpecialFrames) do
        special = special or name == "BattleLedgerForeverFrame"
    end
    T.ok(special, "Escape closes it")
    T.contains(w:VisibleText(UI.frame), "Battle Ledger Forever")
    T.contains(w:VisibleText(UI.frame), "Testchar Brightwood, rank 2")
    w:Click(UI.frame.tabButtons.history)
    T.eq(UI.CurrentTab(), "history")
    T.eq(w.ns.db.settings.window.tab, "history")
    w:Click(UI.frame.close)
    T.no(UI.IsShown())
    w:Reload()
    w.ns.UI.Toggle()
    T.eq(w.ns.UI.CurrentTab(), "history", "the last tab, after a /reload")
end)

T.test("tabs are built the first time they are shown", function()
    local w = H.LoggedIn()
    local UI = w.ns.UI
    UI.Show()
    T.ok(UI.Page("overview"))
    T.eq(UI.Page("history"), nil)
    UI.ShowTab("history")
    T.ok(UI.Page("history"))
    T.no(UI.Page("overview"):IsShown())
end)

T.test("every tab, empty and with 300 matches, in English and in French", function()
    ShowEveryTab(H.LoggedIn(), "empty")
    ShowEveryTab(WithMatches(300), "300 matches")
    ShowEveryTab(WithMatches(300, { locale = "frFR" }), "French")
end)

T.test("every tab while the game hides its values", function()
    local w = WithMatches(50)
    w:SetSecret("rank", true)
    w:SetSecret("kills", true)
    w:SetSecret("rankTotal", true)
    w.ns.UI.Show()
    ShowEveryTab(w, "hidden values")
    T.contains(w:VisibleText(w.ns.UI.frame), "hidden by the game")
end)

T.test("the window opens in combat", function()
    local w = H.LoggedIn()
    w.state.inCombat = true
    w.ns.UI.Toggle()
    T.ok(w.ns.UI.IsShown())
end)

T.test("a refresh waits for the events to calm down and only touches the visible tab", function()
    local w = WithMatches(60)
    local UI = w.ns.UI
    UI.ShowTab("history")
    local list = UI.Page("history").list
    list:SetOffset(5)
    for _ = 1, 10 do
        w:Fire("UPDATE_FACTION")
        w:Fire("PLAYER_PVP_KILLS_CHANGED")
    end
    w:Advance(1)
    T.noErrors(w)
    T.eq(list.offset, 5, "the list keeps its place")
    T.eq(UI.Page("kills"), nil, "a tab not shown is not built")
end)

T.test("overview: a match played shows in the blocks, a click opens the tab", function()
    local w = H.LoggedIn()
    w:Advance(5)
    w:PlayMatch("Warsong Gulch", 489, { points = 100, kills = 7 })
    local UI = w.ns.UI
    UI.Show()
    local page = UI.Page("overview")
    T.contains(w:VisibleText(page.last), "Warsong Gulch")
    T.contains(w:VisibleText(page.today), "1")
    w:Click(page.kills)
    T.eq(UI.CurrentTab(), "kills")
    UI.ShowTab("overview")
    w:Click(page.rank)
    T.eq(UI.CurrentTab(), "ranks")
end)

T.test("overview: the welcome block can be closed for good", function()
    local w = H.LoggedIn()
    local UI = w.ns.UI
    UI.Show()
    local page = UI.Page("overview")
    T.ok(page.welcome:IsShown())
    w:Click(page.welcome.ok)
    T.eq(w.ns.db.settings.window.welcomeDismissed, true)
    UI.Refresh()
    T.no(page.welcome:IsShown())
end)

T.test("ranks: one row per battleground, tooltips with the sources", function()
    local w = H.LoggedIn()
    local UI = w.ns.UI
    UI.ShowTab("ranks")
    local page = UI.Page("ranks")
    local text = w:VisibleText(page)
    T.contains(text, "Warsong Gulch")
    T.contains(text, "Arathi Basin")
    T.contains(text, "Alterac Valley")
    w:Hover(page.rows[1])
    CheckTip(w, "rank row tooltip")
    T.contains(w:TooltipText(), "Forum estimate")
    local av
    for _, row in ipairs(page.rows) do
        if row.data and row.data.key == "30" then
            av = row
        end
    end
    T.ok(av, "Alterac Valley has a row")
    w:Hover(av)
    CheckTip(w, "Alterac Valley tooltip")
    local tip = w:TooltipText()
    T.contains(tip, "Built-in starting value: median measured by Rank Points Forever at one player's, "
        .. "from 15 November to 8 December 2026 (matches: 14).")
    T.contains(tip, "Alterac Valley gave 0 point in each of the 27 matches measured")
end)

T.test("ranks: the Call to Arms menu sets the battleground until the reset", function()
    local w = H.LoggedIn()
    local UI = w.ns.UI
    UI.ShowTab("ranks")
    local page = UI.Page("ranks")
    w:Click(page.ctaButton)
    local menu = w.env.BattleLedgerForeverMenu
    T.ok(menu:IsShown())
    local item = Find(w, menu, "Arathi Basin")
    T.ok(item, "the battleground is in the menu")
    w:Click(item)
    T.no(menu:IsShown())
    T.contains(w:ChatText(), "Arathi Basin is the Call to Arms battleground until the weekly reset.")
    T.contains(w:VisibleText(page), "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:0|t Arathi Basin")
end)

T.test("ranks: forgetting the measures needs a second click", function()
    local w = WithMatches(30)
    local UI = w.ns.UI
    UI.ShowTab("ranks")
    local page = UI.Page("ranks")
    w:Click(page.forget)
    T.eq(w.ns.db.measuresFrom, nil, "not on the first click")
    T.eq(page.forget:GetText(), "Confirm?")
    w:Advance(6)
    T.eq(page.forget:GetText(), "Forget measures", "disarmed after 5 s")
    w:Click(page.forget)
    w:Click(page.forget)
    T.eq(w.ns.db.measuresFrom, NOW + 6)
    T.eq(#w.ns.db.matches, 30, "the history is kept")
end)

T.test("battlegrounds: filters are saved, the share window opens", function()
    local w = WithMatches(100)
    local UI = w.ns.UI
    UI.ShowTab("battlegrounds")
    local page = UI.Page("battlegrounds")
    local filters = w.ns.db.settings.filters.bg
    T.eq(filters.period, "season")
    w:Click(page.filters.period)
    T.eq(filters.period, "all")
    w:Click(page.filters.char)
    T.eq(filters.char, "all")
    T.contains(w:VisibleText(page), "Warsong Gulch")
    w:Click(page.share)
    local share = w.env.BattleLedgerForeverShare
    T.ok(share:IsShown())
    T.contains(share.codeText or "", "BLF1:")
    share.paste:SetText("not a code")
    w:Click(share.import)
    T.contains(w:VisibleText(share), "No code found")
end)

T.test("history: most recent first, scrolling, deleting with a right click", function()
    local w = WithMatches(60)
    local UI = w.ns.UI
    UI.ShowTab("history")
    local page = UI.Page("history")
    local list = page.list
    T.eq(#list.items, 60)
    T.ok(list.items[1].time > list.items[2].time, "most recent first")
    T.contains(w:VisibleText(page), "matches: 60")
    w:Wheel(list, -1)
    T.eq(list.offset, 3)
    w:Wheel(list, 1)
    T.eq(list.offset, 0)
    list:SetOffset(1000)
    T.eq(list.offset, 40, "never past the end")
    list:SetOffset(0)
    local first = list.rows[1].item
    local tip = w:TooltipText(w:Hover(list.rows[1]))
    T.contains(tip, "Right click: delete")
    w:Click(list.rows[1], "RightButton")
    local confirm = w.env.BattleLedgerForeverConfirm
    T.ok(confirm:IsShown())
    w:Click(confirm.accept)
    T.eq(#w.ns.db.matches, 59)
    T.ok(list.rows[1].item ~= first, "the list was refreshed")
end)

T.test("history: a new filter goes back to the top, a refresh does not", function()
    local w = WithMatches(80)
    local UI = w.ns.UI
    UI.ShowTab("history")
    local page = UI.Page("history")
    page.list:SetOffset(20)
    UI.Refresh()
    T.eq(page.list.offset, 20)
    w:Click(page.filters.result or page.filters.cta)
    T.eq(page.list.offset, 0)
    w:Click(page.export)
    T.ok(w.env.BattleLedgerForeverExport:IsShown())
end)

T.test("kills: chart of 7, 30 or 90 days, character or account", function()
    local w = WithMatches(40)
    local UI = w.ns.UI
    UI.ShowTab("kills")
    local page = UI.Page("kills")
    T.eq(#page.series, 30)
    local shown = 0
    for _, bar in ipairs(page.bars) do
        if bar:IsShown() then
            shown = shown + 1
        end
    end
    T.eq(shown, 30)
    w:Click(page.dayButtons[1])
    T.eq(w.ns.db.settings.kills.days, 7)
    T.eq(#page.series, 7)
    T.no(page.bars[8]:IsShown())
    w:Click(page.dayButtons[3])
    T.eq(#page.series, 90)
    w:Click(page.scopeButtons[2])
    T.eq(w.ns.db.settings.kills.scope, "account")
    local today = page.bars[90]
    T.eq(today.item.day, "2026-12-08")
    local tip = w:TooltipText(w:Hover(today))
    T.contains(tip, "HKs:")
    T.contains(w:VisibleText(page), "1,200")
end)

T.test("characters: sort, ignore, follow and delete", function()
    local w = H.World()
    w.saved.BattleLedgerForeverDB = {
        version = 1,
        characters = {
            ["Ardan Stonebrook"] = { name = "Ardan", surname = "Stonebrook", kills = 500, level = 30, class = "MAGE" },
            ["Brisa Vale"] = { name = "Brisa", surname = "Vale", kills = 300, level = 20 },
        },
    }
    w:Login()
    local UI = w.ns.UI
    UI.ShowTab("characters")
    local page = UI.Page("characters")
    T.eq(#page.rows, 3)
    w:Click(page.header.buttons.kills)
    T.eq(w.ns.db.settings.characters.sort, "kills")
    T.eq(page.rows[1].key, "Testchar Brightwood")
    w:Click(page.header.buttons.kills)
    T.eq(page.rows[1].key, "Brisa Vale", "reversed")
    w:Click(page.header.buttons.name)
    T.eq(page.rows[1].key, "Ardan Stonebrook", "names from A")

    -- Ignore Ardan: it leaves the list, the box shows it again.
    local row = page.list.rows[1]
    w:Click(row, "RightButton")
    local menu = w.env.BattleLedgerForeverMenu
    w:Click(Find(w, menu, "Ignore"))
    T.eq(w.ns.db.characters["Ardan Stonebrook"].ignored, true)
    T.eq(#page.rows, 2)
    T.contains(w:VisibleText(page), "Show ignored characters (1)")
    w:Click(page.showIgnored)
    T.eq(#page.rows, 3)
    T.contains(w:VisibleText(page), "(ignored)")

    -- The character played cannot be deleted; another one can.
    for _, r in ipairs(page.list.rows) do
        if r.item and r.item.key == "Testchar Brightwood" then
            w:Hover(r)
            T.contains(w:TooltipText(), "cannot be deleted, but it can be ignored")
            w:Click(r, "RightButton")
            T.eq(Find(w, menu, "Delete"), nil)
            UI.CloseMenu()
        end
    end
    for _, r in ipairs(page.list.rows) do
        if r.item and r.item.key == "Brisa Vale" then
            w:Click(r, "RightButton")
            w:Click(Find(w, menu, "Delete"))
            w:Click(w.env.BattleLedgerForeverConfirm.accept)
        end
    end
    T.eq(w.ns.db.characters["Brisa Vale"], nil)
end)

T.test("counter: off by default, lines, lock and position", function()
    local w = H.LoggedIn()
    local UI = w.ns.UI
    T.eq(UI.Counter(), nil, "not even created")
    w.ns.db.settings.counter.shown = true
    UI.UpdateCounter()
    local counter = w.env.BattleLedgerForeverCounter
    T.ok(counter:IsShown())
    local text = w:VisibleText(counter)
    T.contains(text, "HKs")
    T.contains(text, "1,200")
    T.contains(text, "To rank 3")
    T.ok(counter:IsMouseEnabled())
    w.ns.db.settings.counter.locked = true
    UI.UpdateCounter()
    T.no(counter:IsMouseEnabled(), "locked: the clicks go through")

    -- Time in queue, every second.
    w:Queue(1, "Warsong Gulch")
    w:Advance(1)
    w:Run(65)
    T.contains(w:VisibleText(counter), "1:06")

    -- Moved, then back to its default place.
    w.ns.db.settings.counter.locked = false
    UI.UpdateCounter()
    counter.__x, counter.__y = 300, 700
    w:Drag(counter)
    T.eq(w.ns.db.positions.counter.x, 300)
    UI.ResetCounterPosition()
    T.eq(w.ns.db.positions.counter, nil)
end)

T.test("minimap button: tooltip, clicks and drag around the minimap", function()
    local w = H.LoggedIn()
    local UI = w.ns.UI
    local b = w.env.BattleLedgerForeverMinimapButton
    T.ok(b and b:IsShown())
    local tip = w:TooltipText(w:Hover(b))
    T.contains(tip, "Rank 2: 700 points to rank 3")
    T.contains(tip, "HKs today: 10")
    CheckTip(w, "minimap tooltip")
    w:Click(b, "LeftButton")
    T.ok(UI.IsShown())
    w:Click(b, "RightButton")
    T.eq(w.openedOptions and w.openedOptions.name, "Battle Ledger Forever")
    -- Drag: the cursor straight above the center of the minimap.
    w.state.cursor = { 1800, 1100 }
    b.__scripts.OnDragStart(b)
    b.__scripts.OnUpdate(b, 0.1)
    b.__scripts.OnDragStop(b)
    T.eq(w.ns.db.settings.minimap.angle, 90)
    w.ns.db.settings.minimap.shown = false
    UI.UpdateMinimapButton()
    T.no(b:IsShown())
end)

T.test("add-on menu of the game: click and tooltip", function()
    local w = H.LoggedIn()
    w.env.BattleLedgerForever_OnAddonCompartmentClick("BattleLedgerForever", "LeftButton")
    T.ok(w.ns.UI.IsShown())
    w.env.BattleLedgerForever_OnAddonCompartmentEnter("BattleLedgerForever", w.env.UIParent)
    T.contains(w:TooltipText(), "Battle Ledger Forever")
    w.env.BattleLedgerForever_OnAddonCompartmentLeave()
end)

T.test("PvP window button: found late, on the right of the tabs, moved with Shift", function()
    local w = H.LoggedIn()
    local env = w.env
    w:Advance(3)
    T.eq(env.BattleLedgerForeverPvPButton:GetParent(), env.UIParent, "no PvP window yet")
    local pvp = env.CreateFrame("Frame", "PVPRankFrame", env.UIParent)
    local tabs = env.CreateFrame("Frame", "CharacterFrameModeTabs", env.UIParent)
    w:Advance(1)
    local b = env.BattleLedgerForeverPvPButton
    T.eq(b:GetParent(), pvp)
    local point, relative, relativePoint = b:GetPoint(1)
    T.eq(point, "BOTTOMLEFT")
    T.eq(relative, tabs)
    T.eq(relativePoint, "BOTTOMRIGHT")
    local tip = w:TooltipText(w:Hover(b))
    T.contains(tip, "Warsong Gulch")
    T.contains(tip, "Win / loss and matches for rank 3")
    T.contains(tip, "Warsong Gulch | 100 / 25    7 W / 28 L")
    CheckTip(w, "PvP tooltip")
    -- A drag without Shift does nothing.
    w:Drag(b)
    T.eq(w.ns.db.positions["pvp:PVPRankFrame"], nil)
    w.state.shift = true
    b.__x, b.__y = 160, 560
    w:Drag(b)
    T.eq(w.ns.db.positions["pvp:PVPRankFrame"].x, 60)
    T.eq(w.ns.db.positions["pvp:PVPRankFrame"].y, -40)
    w:Click(b)
    T.ok(w.ns.UI.IsShown())
    w.ns.UI.ResetPositions()
    T.eq(w.ns.db.positions["pvp:PVPRankFrame"], nil)
end)

T.test("PvP window button: another frame with /blf attach, then /blf auto", function()
    local w = H.LoggedIn()
    local env = w.env
    local UI = w.ns.UI
    local ok, msg = UI.SetPvPFrame("NoSuchFrame")
    T.no(ok)
    T.contains(msg, "No frame named")
    local other = env.CreateFrame("Frame", "HonorFrame", env.UIParent)
    ok = UI.SetPvPFrame("HonorFrame")
    T.ok(ok)
    T.eq(env.BattleLedgerForeverPvPButton:GetParent(), other)
    T.eq(w.ns.db.settings.pvpButton.frame, "HonorFrame")
    local pvp = env.CreateFrame("Frame", "PVPRankFrame", env.UIParent)
    msg = UI.AutoPvPFrame()
    T.contains(msg, "Automatic detection")
    T.eq(env.BattleLedgerForeverPvPButton:GetParent(), pvp)
end)

T.test("queue pop: sound on Master, flash, countdown, second sound, closed on entering", function()
    local w = H.LoggedIn()
    w:Queue(1, "Warsong Gulch")
    w:Advance(120)
    w:QueuePop(1, { expiration = 40 })
    T.eq(#w.sounds, 1)
    T.eq(w.sounds[1].id, 8459)
    T.eq(w.sounds[1].channel, "Master")
    T.eq(w.flashes, 1)
    local alert = w.env.BattleLedgerForeverTagAlert
    T.ok(alert:IsShown())
    local text = w:VisibleText(alert)
    T.contains(text, "Warsong Gulch: enter now")
    T.contains(text, "0:40 left to enter")
    w:Run(31)
    T.eq(#w.sounds, 2, "second sound 10 s before the end")
    w:Run(3)
    T.eq(#w.sounds, 2, "only once")
    w:QueueEnter(1, 489)
    T.no(alert:IsShown())
end)

T.test("queue pop: unreadable expiration, declined invitation, options off", function()
    local w = H.LoggedIn()
    w:Queue(1, "Arathi Basin")
    w:SetSecret("queueTime", true)
    w:QueuePop(1)
    local alert = w.env.BattleLedgerForeverTagAlert
    w:Run(12)
    T.contains(w:VisibleText(alert), "Invitation 12 s ago")
    w:SetSecret("queueTime", false)
    w:QueueDrop(1)
    T.no(alert:IsShown(), "closed when the invitation ends")

    local settings = w.ns.db.settings.alerts
    settings.tagSound, settings.tagFlash, settings.tagCountdown = false, false, false
    w.sounds, w.flashes = {}, 0
    w:Queue(2, "Warsong Gulch")
    w:QueuePop(2)
    T.eq(#w.sounds, 0)
    T.eq(w.flashes, 0)
    T.no(alert:IsShown())
end)

T.test("the sound chosen in the options is played, and can be tried", function()
    local w = H.LoggedIn()
    w.ns.UI.OpenOptions()
    local panel = w.env.BattleLedgerForeverOptions
    w:Click(panel.soundChoice)
    T.eq(w.ns.db.settings.alerts.tagSoundChoice, 2)
    T.eq(w.sounds[#w.sounds].id, 8960, "played when chosen")
    w:Click(panel.soundTry)
    T.eq(w.sounds[#w.sounds].id, 8960)
    T.eq(w.sounds[#w.sounds].channel, "Master")
    w:Queue(1, "Warsong Gulch")
    w:QueuePop(1)
    T.eq(w.sounds[#w.sounds].id, 8960)
end)

T.test("weekly cap: a line in the chat and a text on the screen, once a week", function()
    local w = H.World()
    w.state.rank.total = 6700
    w:Login()
    w:Advance(5)
    w:PlayMatch("Warsong Gulch", 489, { points = 100 })
    local chat = w:ChatText()
    T.contains(chat, "Weekly cap reached: battlegrounds give no more rank points before the reset")
    T.contains(chat, "[error frame] Weekly cap reached")
    w:ClearChat()
    w:PlayMatch("Warsong Gulch", 489, { points = 100 })
    T.notContains(w:ChatText(), "[error frame]")
end)

T.test("weekly cap alert turned off", function()
    local w = H.World()
    w.state.rank.total = 6700
    w:Login()
    w.ns.db.settings.alerts.cap = false
    w:Advance(5)
    w:PlayMatch("Warsong Gulch", 489, { points = 100 })
    T.notContains(w:ChatText(), "[error frame]")
end)

T.test("options: registered in the AddOns menu, every box changes its setting", function()
    local w = H.LoggedIn()
    T.eq(#w.categories, 1)
    T.eq(w.categories[1].name, "Battle Ledger Forever")
    T.ok(w.categories[1].registered)
    w.ns.UI.OpenOptions()
    local panel = w.env.BattleLedgerForeverOptions
    T.ok(panel:IsShown())
    CheckGameText(w:VisibleText(panel), "options")
    T.ok(panel.minimap:GetChecked())
    w:Click(panel.minimap)
    T.eq(w.ns.db.settings.minimap.shown, false)
    T.no(w.env.BattleLedgerForeverMinimapButton:IsShown())
    T.no(panel.counterLock:IsEnabled(), "counter lines greyed while it is hidden")
    w:Click(panel.counter)
    T.eq(w.ns.db.settings.counter.shown, true)
    T.ok(w.env.BattleLedgerForeverCounter:IsShown())
    T.ok(panel.counterLock:IsEnabled())
    w:Click(panel.counterRows.session)
    T.eq(w.ns.db.settings.counter.rows.session, true)
    T.contains(w:VisibleText(w.env.BattleLedgerForeverCounter), "Session")
    w:Click(panel.matchLine)
    T.eq(w.ns.db.settings.alerts.matchLine, false)
    w:Click(panel.useCommunity)
    T.eq(w.ns.db.settings.data.useCommunity, false)
    -- Every option has a tooltip.
    for _, check in ipairs({ panel.pvpButton, panel.tagFlash, panel.capAlert, panel.useCommunity }) do
        T.ok(#w:TooltipText(w:Hover(check)) > 0)
    end
    for _, button in ipairs({ panel.resetPositions, panel.importAgain, panel.forget, panel.export, panel.share,
        panel.characters, panel.clearCommunity, panel.counterReset }) do
        local tip = w:TooltipText(w:Hover(button))
        T.ok(tip:find("\n"), "a tooltip with an explanation")
    end
end)

T.test("options: the import state, the buttons of the data section", function()
    local w = H.LoggedIn()
    w.ns.UI.OpenOptions()
    local panel = w.env.BattleLedgerForeverOptions
    local text = w:VisibleText(panel)
    T.contains(text, "Honorable Kills Forever: not taken yet")
    T.contains(text, "Rank Points Forever is not enabled")
    w:Click(panel.importAgain)
    T.contains(w:ChatText(), "Honorable Kills Forever is not enabled")
    w:Click(panel.export)
    T.ok(w.env.BattleLedgerForeverExport:IsShown())
    w:Click(panel.characters)
    T.eq(w.ns.UI.CurrentTab(), "characters")
    T.eq(w.ns.UI.frame:GetFrameStrata(), "DIALOG", "above the options of the game")
    w.ns.UI.Hide()
    T.eq(w.ns.UI.frame:GetFrameStrata(), "HIGH")
end)

T.test("options in combat: opened after the combat", function()
    local w = H.LoggedIn()
    w.state.inCombat = true
    w.ns.UI.OpenOptions()
    w.ns.UI.OpenOptions()
    T.eq(w.openedOptions, nil)
    local _, count = w:ChatText():gsub("This will open after the combat.", "")
    T.eq(count, 1, "said once")
    w.state.inCombat = false
    w:Fire("PLAYER_REGEN_ENABLED")
    T.eq(w.openedOptions and w.openedOptions.name, "Battle Ledger Forever")
end)

T.test("positions: saved relative to the screen, reset all at once", function()
    local w = H.LoggedIn()
    local UI = w.ns.UI
    UI.Show()
    local frame = UI.frame
    frame.__x, frame.__y = 250, 900
    w:Drag(frame)
    T.eq(w.ns.db.positions.main.x, 250)
    T.eq(w.ns.db.positions.main.y, -180)
    w:Reload()
    w.ns.UI.Show()
    local point, _, _, x, y = w.ns.UI.frame:GetPoint(1)
    T.eq(point, "TOPLEFT")
    T.eq(x, 250)
    T.eq(y, -180)
    w.ns.db.settings.minimap.angle = 10
    w.ns.UI.ResetPositions()
    T.eq(w.ns.db.positions.main, nil)
    T.eq(w.ns.db.settings.minimap.angle, 200)
    point = w.ns.UI.frame:GetPoint(1)
    T.eq(point, "CENTER")
end)
