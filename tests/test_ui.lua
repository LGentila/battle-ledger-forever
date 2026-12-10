-- The windows: the panel and its three tabs, docked to the PvP tab or alone,
-- with and without the game's templates; counter, buttons, alerts, options.
-- Every text drawn is checked against the rules of the game's font.
local T, H = ...
local Mock = H.Mock

local NOW = Mock.DEFAULT_NOW
local TABS = { "summary", "statistics", "characters" }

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

-- An element of the last menu of the game, by its text.
local function MenuItem(w, text)
    for _, item in ipairs(w.contextMenu and w.contextMenu.root.__items or {}) do
        if item.text == text then
            return item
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

-- The Summary tab, its welcome text already closed.
local function Summary(w)
    w.ns.db.settings.window.welcomeDismissed = true
    w.ns.UI.ShowTab("summary")
    return w.ns.UI.Page("summary")
end

-- The PvP window of Forever and its column of tabs, created after the login
-- (hidden, as long as the player has not opened it) and found by the add-on.
local function PvPWindow(w, opts)
    opts = opts or {}
    local env = w.env
    local pvp = env.CreateFrame("Frame", "PVPRankFrame", env.UIParent)
    pvp:SetFrameStrata("MEDIUM")
    pvp:SetFrameLevel(10)
    pvp:Hide()
    local tabs
    if not opts.noTabs then
        tabs = env.CreateFrame("Frame", "CharacterFrameModeTabs", env.UIParent)
    end
    w:Advance(1)
    return pvp, tabs
end

---------------------------------------------------------------------------
-- The panel
---------------------------------------------------------------------------
T.test("the panel opens with /blf, closes with Escape and keeps its tab", function()
    local w = H.LoggedIn()
    local UI = w.ns.UI
    T.no(UI.IsShown())
    w:Slash("/blf")
    T.ok(UI.IsShown())
    T.eq(UI.Mode(), "alone", "no PvP window: alone")
    T.eq(UI.CurrentTab(), "summary")
    local special = false
    for _, name in ipairs(w.env.UISpecialFrames) do
        special = special or name == "BattleLedgerForeverFrame"
    end
    T.ok(special, "Escape closes it")
    T.ok(UI.frame.native, "the game's window")
    T.eq(UI.frame.TitleContainer.TitleText:GetText(), "Battle Ledger Forever")
    T.eq(#UI.frame.Tabs, 3)
    T.eq(UI.frame.Tabs[1]:GetText(), "Summary")
    T.eq(UI.frame.Tabs[2]:GetText(), "Statistics")
    T.eq(UI.frame.Tabs[3]:GetText(), "Characters")
    w:Click(UI.frame.Tabs[2])
    T.eq(UI.CurrentTab(), "statistics")
    T.eq(w.ns.db.settings.window.tab, "statistics")
    w:Click(UI.frame.close)
    T.no(UI.IsShown())
    T.eq(w.ns.db.settings.window.withPvP, true, "closed alone: the choice for the PvP tab stays")
    w:Reload()
    w:Slash("/blf")
    T.eq(w.ns.UI.CurrentTab(), "statistics", "the last tab, after a /reload")
    w:Slash("/blf")
    T.no(w.ns.UI.IsShown(), "/blf again closes it")
end)

T.test("tabs are built the first time they are shown", function()
    local w = H.LoggedIn()
    local UI = w.ns.UI
    UI.Show()
    T.ok(UI.Page("summary"))
    T.eq(UI.Page("characters"), nil)
    UI.ShowTab("characters")
    T.ok(UI.Page("characters"))
    T.no(UI.Page("summary"):IsShown())
    UI.ShowTab("nothing")
    T.eq(UI.CurrentTab(), "summary", "an unknown tab: the first one")
end)

T.test("every tab, empty and with 300 matches, in English and in French", function()
    ShowEveryTab(H.LoggedIn(), "empty")
    ShowEveryTab(WithMatches(300), "300 matches")
    local w = WithMatches(300, { locale = "frFR" })
    ShowEveryTab(w, "French")
    T.eq(w.ns.UI.frame.Tabs[1]:GetText(), "Résumé")
    w.ns.UI.ShowTab("summary")
    T.contains(w:VisibleText(w.ns.UI.Page("summary")), "Bienvenue")
end)

T.test("every tab while the game hides its values", function()
    local w = WithMatches(50)
    w:SetSecret("rank", true)
    w:SetSecret("kills", true)
    w:SetSecret("rankTotal", true)
    w.ns.UI.Show()
    ShowEveryTab(w, "hidden values")
    w.ns.UI.ShowTab("summary")
    T.contains(w:VisibleText(w.ns.UI.Page("summary").status), "hidden by the game")
end)

T.test("the panel opens in combat", function()
    local w = H.LoggedIn()
    w.state.inCombat = true
    w.ns.UI.Toggle()
    T.ok(w.ns.UI.IsShown())
end)

T.test("a refresh waits for the events to calm down and only touches the visible tab", function()
    local w = H.World()
    local characters = {}
    for i = 1, 24 do
        local name = "Alt" .. string.char(96 + i) .. " Stonebrook"
        characters[name] = { name = name:match("^%S+"), surname = "Stonebrook", kills = i * 10, level = 20 }
    end
    w.saved.BattleLedgerForeverDB = { version = 2, characters = characters }
    w:Login()
    local UI = w.ns.UI
    UI.ShowTab("characters")
    local list = UI.Page("characters").list
    T.eq(#list.items, 25)
    list:SetOffset(5)
    for _ = 1, 10 do
        w:Fire("UPDATE_FACTION")
        w:Fire("PLAYER_PVP_KILLS_CHANGED")
    end
    w:Advance(1)
    T.noErrors(w)
    T.eq(list.offset, 5, "the list keeps its place")
    T.eq(UI.Page("statistics"), nil, "a tab not shown is not built")
end)

T.test("the panel without the game's templates: the add-on's own drawing", function()
    local w = H.LoggedIn({ noTemplates = true })
    local UI = w.ns.UI
    UI.Show()
    T.eq(UI.templates.ButtonFrameTemplate, false)
    T.no(UI.frame.native)
    ShowEveryTab(w, "without the templates")
    T.contains(w:VisibleText(UI.frame), "Battle Ledger Forever")
    -- The dropdowns are buttons that go through the choices.
    UI.ShowTab("statistics")
    local page = UI.Page("statistics")
    T.no(page.char.native)
    w:Click(page.char)
    T.eq(w.ns.db.settings.filters.bg.char, "all")
    T.contains(w:VisibleText(page), "All characters")
    -- The menus are the add-on's own.
    w:Click(UI.frame.Tabs[1])
    T.eq(UI.CurrentTab(), "summary")
    local summary = Summary(w)
    w:Click(summary.cta)
    local menu = w.env.BattleLedgerForeverMenu
    T.ok(menu:IsShown())
    T.eq(Find(w, menu, "Call to Arms"), nil, "no title in the add-on's menu")
    w:Click(Find(w, menu, "Arathi Basin"))
    T.contains(w:ChatText(), "Arathi Basin is the Call to Arms battleground until the weekly reset.")
    w:Click(UI.frame.close)
    T.no(UI.IsShown())
end)

-- The brown of a window: the game's art, or the plain color, over the whole
-- frame but its title bar.
local function CheckBrown(window, atlas, where)
    local bg = window.windowBg
    T.ok(bg and bg:IsShown(), where .. ": a background")
    T.eq(table.concat({ bg:GetDrawLayer() }, " "), "BACKGROUND -7", where .. ": below the boxes")
    if atlas then
        T.eq(bg:GetAtlas(), "UI-Character-Info-General-BG", where .. ": the art of the character window")
    else
        T.eq(bg:GetAtlas(), nil, where)
        T.eq(table.concat(bg.__color, ","), "0.16,0.11,0.06,1", where .. ": brown")
    end
    if window.native then
        T.no(window.Bg:IsShown(), where .. ": no grey rock")
    else
        T.eq(select(4, window:GetBackdropColor()), 0, where .. ": no black backdrop")
    end
end

T.test("the windows are brown like the character window, their boxes a shade of it", function()
    for _, case in ipairs({
        { label = "the game's art" },
        { label = "without the art", opts = { noAtlases = true } },
        { label = "without the templates", opts = { noTemplates = true } },
    }) do
        local w = H.LoggedIn(case.opts)
        local UI = w.ns.UI
        local atlas = not (case.opts and case.opts.noAtlases)
        UI.Show()
        CheckBrown(UI.frame, atlas, case.label)
        T.eq(UI.art["UI-Character-Info-General-BG"], atlas, case.label)
        local inset = UI.Page("summary").whereInset
        if inset.native then
            T.eq(table.concat(inset.Bg.__color, ","), "0,0,0,0.45", case.label .. ": a shade, not the grey marble")
            T.eq(inset.Bg:GetTexture(), nil)
        else
            T.eq(select(4, inset:GetBackdropColor()), 0.45, case.label)
        end
        CheckBrown(UI.ShowShare(), atlas, case.label .. ", share window")
        w:Slash("/blf check")
        CheckBrown(w.env.BattleLedgerForeverCheck, atlas, case.label .. ", /blf check")
        T.contains(w.env.BattleLedgerForeverCheck.text,
            "art: UI-Character-Info-General-BG=" .. (atlas and "yes" or "no"))
        T.noErrors(w)
    end
end)

---------------------------------------------------------------------------
-- Docked to the PvP tab
---------------------------------------------------------------------------
T.test("docked: the panel opens and closes with the PvP tab, on the right of its tabs", function()
    local w = H.LoggedIn()
    local UI = w.ns.UI
    local window = w.ns.db.settings.window
    local pvp, tabs = PvPWindow(w)
    T.no(UI.IsShown(), "the PvP tab is not open")
    pvp:Show()
    T.ok(UI.IsShown(), "opened with the PvP tab")
    T.eq(UI.Mode(), "docked")
    T.eq(UI.CurrentTab(), "summary")
    T.eq(UI.frame:GetParent(), pvp)
    T.eq(UI.frame:GetFrameStrata(), "MEDIUM")
    T.eq(UI.frame:GetFrameLevel(), 60, "above the PvP window")
    local point, relative, relativePoint, x, y = UI.frame:GetPoint(1)
    T.eq(point, "TOPLEFT")
    T.eq(relative, tabs)
    T.eq(relativePoint, "TOPRIGHT")
    T.eq(x, 2)
    T.eq(y, 0)
    -- Docked, it does not move.
    UI.frame.__x, UI.frame.__y = 250, 900
    w:Drag(UI.frame)
    T.eq(w.ns.db.positions.main, nil)
    pvp:Hide()
    T.no(UI.IsShown(), "closed with it, and really hidden: Escape opens the game menu")
    T.eq(window.withPvP, true)
    pvp:Show()
    T.ok(UI.IsShown())

    -- Escape: closed, the choice stays.
    UI.frame:Hide()
    T.eq(window.withPvP, true)
    pvp:Hide()
    pvp:Show()
    T.ok(UI.IsShown())

    -- The close button: it no more opens with the PvP tab.
    w:Click(UI.frame.close)
    T.no(UI.IsShown())
    T.eq(window.withPvP, false)
    pvp:Hide()
    pvp:Show()
    T.no(UI.IsShown(), "not opened again")

    -- Opened by hand beside the PvP tab: it opens with it again.
    w:Slash("/blf")
    T.ok(UI.IsShown())
    T.eq(UI.Mode(), "docked")
    T.eq(window.withPvP, true)
    w:Slash("/blf")
    T.eq(window.withPvP, false, "closed by hand beside the PvP tab")
end)

T.test("docked: alone elsewhere, docked when the PvP tab opens", function()
    local w = H.LoggedIn()
    local UI = w.ns.UI
    local pvp = PvPWindow(w)
    UI.Show()
    T.eq(UI.Mode(), "alone")
    T.eq(UI.frame:GetParent(), w.env.UIParent)
    T.eq(UI.frame:GetFrameStrata(), "HIGH")
    UI.frame.__x, UI.frame.__y = 250, 900
    w:Drag(UI.frame)
    T.eq(w.ns.db.positions.main.x, 250, "alone, it moves")
    UI.ShowTab("characters")
    pvp:Show()
    T.eq(UI.Mode(), "docked")
    T.eq(UI.frame:GetParent(), pvp)
    T.eq(UI.CurrentTab(), "characters", "the same tab")
    pvp:Hide()
    T.no(UI.IsShown())
    UI.Show()
    T.eq(UI.Mode(), "alone", "back to its place")
    T.eq(UI.frame:GetParent(), w.env.UIParent)
    local point, _, _, x, y = UI.frame:GetPoint(1)
    T.eq(point, "TOPLEFT")
    T.eq(x, 250)
    T.eq(y, -180)
end)

T.test("docked: the PvP window open when found, without its column of tabs", function()
    local w = H.LoggedIn()
    local UI = w.ns.UI
    local env = w.env
    w:Advance(2)
    local pvp = env.CreateFrame("Frame", "PVPRankFrame", env.UIParent)
    T.no(UI.IsShown())
    w:Advance(1)
    T.ok(UI.IsShown(), "opened as soon as it is found")
    T.eq(UI.Mode(), "docked")
    local point, relative, relativePoint, x, y = UI.frame:GetPoint(1)
    T.eq(point, "TOPLEFT")
    T.eq(relative, pvp)
    T.eq(relativePoint, "TOPRIGHT")
    T.eq(x, 68)
    T.eq(y, -30)
    T.noErrors(w)
end)

T.test("docked: /blf attach docks the panel to the frame chosen, /blf auto goes back", function()
    local w = H.LoggedIn()
    local env = w.env
    local UI = w.ns.UI
    local ok, msg = UI.SetPvPFrame("NoSuchFrame")
    T.no(ok)
    T.contains(msg, "No frame named")
    local other = env.CreateFrame("Frame", "HonorFrame", env.UIParent)
    other:Hide()
    ok = UI.SetPvPFrame("HonorFrame")
    T.ok(ok)
    T.eq(w.ns.db.settings.pvpButton.frame, "HonorFrame")
    T.eq(env.BattleLedgerForeverPvPButton:GetParent(), other)
    local point, relative, relativePoint, x, y = env.BattleLedgerForeverPvPButton:GetPoint(1)
    T.eq(point, "TOPRIGHT")
    T.eq(relative, other)
    T.eq(relativePoint, "TOPRIGHT")
    T.eq(x, -8)
    T.eq(y, -30)
    T.no(UI.IsShown())
    other:Show()
    T.ok(UI.IsShown())
    T.eq(UI.frame:GetParent(), other)
    point, relative, relativePoint, x, y = UI.frame:GetPoint(1)
    T.eq(point, "TOPLEFT")
    T.eq(relative, other)
    T.eq(relativePoint, "TOPRIGHT")
    T.eq(x, 4)
    T.eq(y, 0)

    local pvp = PvPWindow(w)
    msg = UI.AutoPvPFrame()
    T.contains(msg, "Automatic detection")
    T.eq(env.BattleLedgerForeverPvPButton:GetParent(), pvp)
    T.no(UI.IsShown(), "the panel left the frame chosen")
    other:Hide()
    other:Show()
    T.no(UI.IsShown(), "the frame chosen before does nothing any more")
    pvp:Show()
    T.ok(UI.IsShown())
    T.eq(UI.frame:GetParent(), pvp)
end)

---------------------------------------------------------------------------
-- Summary
---------------------------------------------------------------------------
T.test("summary: the welcome text first, then the rank and the weekly cap", function()
    local w = H.LoggedIn()
    local UI = w.ns.UI
    UI.Show()
    local page = UI.Page("summary")
    T.ok(page.welcome:IsShown())
    T.no(page.rank:IsShown(), "the welcome text takes the place of the rank")
    T.no(page.cap:IsShown())
    local text = w:VisibleText(page.welcome)
    T.contains(text, "Welcome! Values in grey are estimates")
    T.contains(text, "No data from HKF or RPF to take.")
    w:Click(page.welcome.ok)
    T.eq(w.ns.db.settings.window.welcomeDismissed, true)
    T.no(page.welcome:IsShown())
    T.ok(page.rank:IsShown())
    T.ok(page.cap:IsShown())
    local rank = w:VisibleText(page.rank)
    T.contains(rank, "Rank 2")
    T.contains(rank, "Season total: 2,000")
    T.contains(rank, "Rank 3 in 700 points")
    local cap = w:VisibleText(page.cap)
    T.contains(cap, "Weekly cap: rank 6")
    T.contains(cap, "4,750 points left")
    T.contains(cap, "reset: ")
    w:Hover(page.rank)
    CheckTip(w, "rank tooltip")
    T.contains(w:TooltipText(), "Season total | 2,000")
    w:Hover(page.cap)
    CheckTip(w, "cap tooltip")
    local tip = w:TooltipText()
    T.contains(tip, "Cap | rank 6 (6,750)")
    T.contains(tip, "Left | 4,750 points")
    T.contains(tip, "Warsong Gulch")
    w:Reload()
    w.ns.UI.Show()
    T.no(w.ns.UI.Page("summary").welcome:IsShown(), "closed for good")
end)

T.test("summary: where to play, the sources in the tooltips", function()
    local w = H.LoggedIn()
    local page = Summary(w)
    local text = w:VisibleText(page)
    T.contains(text, "Where to play")
    T.contains(text, "Warsong Gulch")
    T.contains(text, "Arathi Basin")
    T.contains(text, "Alterac Valley")
    T.contains(text, "grey: estimate")
    T.contains(w:VisibleText(page.whereHeader), "Points/h")
    T.contains(w:VisibleText(page.whereHeader), "Rank 3")
    w:Hover(page.whereRows[1])
    CheckTip(w, "where row tooltip")
    T.contains(w:TooltipText(), "Forum estimate")
    T.contains(w:TooltipText(), "Right click: set the Call to Arms.")
    local av
    for _, row in ipairs(page.whereRows) do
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

T.test("summary: the Call to Arms menu sets the battleground until the reset", function()
    local w = H.LoggedIn()
    local page = Summary(w)
    T.contains(w:VisibleText(page.cta), "Call to Arms: ")
    w:Hover(page.cta)
    CheckTip(w, "Call to Arms tooltip")
    w:Click(page.cta)
    local items = w:MenuItems()
    T.eq(items[1], "Call to Arms")
    T.eq(items[2], "Automatic (calendar)")
    T.eq(items[3], "No Call to Arms")
    T.ok(MenuItem(w, "Automatic (calendar)").isSelected())
    T.ok(MenuItem(w, "Arathi Basin"), "the battlegrounds of the game")
    w:PickMenuItem("Arathi Basin")
    T.contains(w:ChatText(), "Arathi Basin is the Call to Arms battleground until the weekly reset.")
    T.contains(w:VisibleText(page), "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:0|t Arathi Basin")
    -- A right click on a row opens the same menu, the choice ticked.
    w:Click(page.whereRows[1], "RightButton")
    T.ok(MenuItem(w, "Arathi Basin").isSelected())
    T.no(MenuItem(w, "Automatic (calendar)").isSelected())
    w:PickMenuItem("No Call to Arms")
    T.contains(w:VisibleText(page.cta), "Call to Arms: none")
    w:Click(page.cta)
    w:PickMenuItem("Automatic (calendar)")
    T.eq(w.ns.db.ctaOverride, nil)
end)

T.test("summary: the weekly cap reached, where to play for honor", function()
    local w = H.World()
    w.state.rank.total = 6700
    w:Login()
    w:Advance(5)
    w:PlayMatch("Warsong Gulch", 489, { points = 100 })
    local page = Summary(w)
    T.contains(w:VisibleText(page.cap), "Cap reached")
    T.contains(w:VisibleText(page.cap), "You can still earn honor.")
    T.contains(w:VisibleText(page), "Where to play for honor")
    local header = w:VisibleText(page.whereHeader)
    T.contains(header, "Honor/match")
    T.contains(header, "Honor/h")
    T.notContains(header, "Points/h")
    w:Hover(page.whereRows[1])
    CheckTip(w, "honor row tooltip")
    T.contains(w:TooltipText(), "Honor of a win")
    w:Hover(page.cap)
    T.contains(w:TooltipText(), "Left | Cap reached")
end)

T.test("summary: today, the last match and the kills", function()
    local w = H.LoggedIn()
    w:Advance(5)
    w:PlayMatch("Warsong Gulch", 489, { points = 100, kills = 7 })
    local page = Summary(w)
    local today = page.today
    T.eq(today.cells.matches.value:GetText(), "1")
    T.eq(today.cells.results.value:GetText(), "1 / 0")
    T.eq(today.cells.points.value:GetText(), "+100")
    T.eq(today.cells.hk.value:GetText(), "17")
    T.contains(w:VisibleText(today), "Last match: Warsong Gulch, victory, +100 points, 1 min ago")
    w:Hover(today)
    CheckTip(w, "today tooltip")
    local tip = w:TooltipText()
    T.contains(tip, "Warsong Gulch, victory | +100")
    T.contains(tip, "Total | 1,207")
end)

T.test("summary: the status line, only when something is going on", function()
    local w = H.LoggedIn()
    local page = Summary(w)
    T.no(page.status:IsShown(), "nothing going on")
    w:Queue(1, "Warsong Gulch")
    w:Run(2, 1)
    T.ok(page.status:IsShown())
    T.contains(w:VisibleText(page.status), "In queue: Warsong Gulch")
    T.contains(w:VisibleText(page.status), "0:02")
    w:Run(3, 1)
    T.contains(w:VisibleText(page.status), "0:05", "every second")
    w:QueuePop(1, { expiration = 40 })
    w:Run(1, 1)
    T.contains(w:VisibleText(page.status), "Battleground ready! Warsong Gulch")
    T.contains(w:VisibleText(page.status), "0:39")
    w:QueueEnter(1, 489)
    w:Run(2, 1)
    T.contains(w:VisibleText(page.status), "Match in progress: Warsong Gulch")
    CheckGameText(w:VisibleText(page.status), "status line")
end)

---------------------------------------------------------------------------
-- Statistics
---------------------------------------------------------------------------
T.test("statistics: the dropdowns of the game, saved; the rows and their tooltips", function()
    local w = WithMatches(100)
    local UI = w.ns.UI
    UI.ShowTab("statistics")
    local page = UI.Page("statistics")
    local filters = w.ns.db.settings.filters.bg
    T.eq(filters.char, "current")
    T.eq(filters.period, "season")
    T.ok(page.char.native)
    T.eq(page.char.Text:GetText(), "This character")
    T.eq(page.period.Text:GetText(), "Season")
    T.eq(table.concat(w:MenuItems(page.period), ", "), "This week, Last week, Season, All time")
    local mine = page.total.agg.matches
    w:PickMenuItem("All characters", page.char)
    T.eq(filters.char, "all")
    T.eq(page.char.Text:GetText(), "All characters")
    T.ok(page.total.agg.matches > mine, "every character")
    w:PickMenuItem("All time", page.period)
    T.eq(filters.period, "all")
    T.eq(page.total.agg.matches, 100)
    local text = w:VisibleText(page)
    T.contains(text, "All battlegrounds")
    T.contains(text, "Warsong Gulch")
    T.contains(text, "Darkspear Islands", "the name of a battleground never played")
    T.notContains(text, "2997")
    w:Hover(page.total)
    CheckTip(w, "total tooltip")
    T.contains(w:TooltipText(), "All time, all characters")
    w:Hover(page.rows[2])
    CheckTip(w, "row tooltip")
    T.contains(w:TooltipText(), "Records")
    w:Reload()
    w.ns.UI.ShowTab("statistics")
    T.eq(w.ns.UI.Page("statistics").period.Text:GetText(), "All time", "kept after a /reload")
end)

T.test("statistics: the share window", function()
    local w = WithMatches(100)
    local UI = w.ns.UI
    UI.ShowTab("statistics")
    local page = UI.Page("statistics")
    T.contains(w:VisibleText(page.community), "Community: no code imported")
    w:Hover(page.share)
    CheckTip(w, "share button tooltip")
    w:Click(page.share)
    local share = w.env.BattleLedgerForeverShare
    T.ok(share:IsShown())
    T.eq(share:GetFrameStrata(), "DIALOG")
    T.contains(share.codeText or "", "BLF1:")
    CheckGameText(w:VisibleText(share), "share window")
    share.paste:SetText("not a code")
    w:Click(share.import)
    T.contains(w:VisibleText(share), "No code found")
    w:Click(share.close)
    T.no(share:IsShown())
end)

---------------------------------------------------------------------------
-- Characters
---------------------------------------------------------------------------
T.test("characters: sort, ignore, follow and delete with the game's menu", function()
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
    T.contains(w:VisibleText(page), "Account total")
    T.eq(page.total.cells.kills:GetText(), "2,000")
    w:Click(page.header.buttons.kills)
    T.eq(w.ns.db.settings.characters.sort, "kills")
    T.eq(page.rows[1].key, "Testchar Brightwood")
    T.eq(page.header.buttons.kills.text:GetText(), "HKs v")
    w:Click(page.header.buttons.kills)
    T.eq(page.rows[1].key, "Brisa Vale", "reversed")
    w:Click(page.header.buttons.name)
    T.eq(page.rows[1].key, "Ardan Stonebrook", "names from A")

    -- Ignore Ardan: it leaves the list and the total, the box shows it again.
    w:Click(page.list.rows[1], "RightButton")
    T.eq(w:MenuItems()[1], "Ardan Stonebrook")
    w:PickMenuItem("Ignore")
    T.eq(w.ns.db.characters["Ardan Stonebrook"].ignored, true)
    T.eq(#page.rows, 2)
    T.eq(page.total.cells.kills:GetText(), "1,500")
    T.contains(w:VisibleText(page), "Show ignored characters (1)")
    w:Click(page.showIgnored)
    T.eq(#page.rows, 3)
    T.contains(w:VisibleText(page), "(ignored)")
    w:Click(page.list.rows[1], "RightButton")
    w:PickMenuItem("Follow")
    T.eq(w.ns.db.characters["Ardan Stonebrook"].ignored, nil)
    T.eq(page.total.cells.kills:GetText(), "2,000")

    -- The character played cannot be deleted; another one can.
    for _, r in ipairs(page.list.rows) do
        if r.item and r.item.key == "Testchar Brightwood" then
            w:Hover(r)
            CheckTip(w, "character tooltip")
            T.contains(w:TooltipText(), "Character being played")
            w:Click(r, "RightButton")
            T.eq(MenuItem(w, "Delete..."), nil)
            T.ok(MenuItem(w, "Cancel"))
        end
    end
    for _, r in ipairs(page.list.rows) do
        if r.item and r.item.key == "Brisa Vale" then
            w:Click(r, "RightButton")
            w:PickMenuItem("Delete...")
            local confirm = w.env.BattleLedgerForeverConfirm
            T.ok(confirm:IsShown())
            T.contains(w:VisibleText(confirm), "Brisa Vale")
            w:Click(confirm.accept)
        end
    end
    T.eq(w.ns.db.characters["Brisa Vale"], nil)
    T.eq(#page.rows, 2)
end)

---------------------------------------------------------------------------
-- Counter, buttons, alerts
---------------------------------------------------------------------------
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
    T.contains(tip, "open or close the panel")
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

T.test("PvP window button: found late, under the column of tabs, moved with Shift", function()
    local w = H.LoggedIn()
    local env = w.env
    w:Advance(3)
    T.eq(env.BattleLedgerForeverPvPButton:GetParent(), env.UIParent, "no PvP window yet")
    local pvp, tabs = PvPWindow(w)
    local b = env.BattleLedgerForeverPvPButton
    T.eq(b:GetParent(), pvp)
    T.eq(b:GetFrameLevel(), 60, "above the PvP window")
    local point, relative, relativePoint, x, y = b:GetPoint(1)
    T.eq(point, "TOP")
    T.eq(relative, tabs)
    T.eq(relativePoint, "BOTTOM")
    T.eq(x, 0)
    T.eq(y, -4)
    pvp:Show()
    T.ok(b:IsVisible())
    local tip = w:TooltipText(w:Hover(b))
    T.contains(tip, "Warsong Gulch")
    T.contains(tip, "Win / loss and matches for rank 3")
    T.contains(tip, "Warsong Gulch | 100 / 25    7 W / 28 L")
    T.contains(tip, "Click: open or close the panel.")
    CheckTip(w, "PvP tooltip")
    -- A drag without Shift does nothing.
    w:Drag(b)
    T.eq(w.ns.db.positions["pvp:PVPRankFrame"], nil)
    w.state.shift = true
    b.__x, b.__y = 160, 560
    w:Drag(b)
    T.eq(w.ns.db.positions["pvp:PVPRankFrame"].x, 60, "from the top left of the column of tabs")
    T.eq(w.ns.db.positions["pvp:PVPRankFrame"].y, -40)
    point, relative, relativePoint, x, y = b:GetPoint(1)
    T.eq(point, "TOPLEFT")
    T.eq(relative, tabs)
    T.eq(relativePoint, "TOPLEFT")
    T.eq(x, 60)
    T.eq(y, -40)
    -- Its click opens or closes the panel, opened here with the PvP tab.
    T.ok(w.ns.UI.IsShown())
    w:Click(b)
    T.no(w.ns.UI.IsShown())
    T.eq(w.ns.db.settings.window.withPvP, false)
    w:Click(b)
    T.ok(w.ns.UI.IsShown())
    T.eq(w.ns.db.settings.window.withPvP, true)
    w.ns.UI.ResetPositions()
    T.eq(w.ns.db.positions["pvp:PVPRankFrame"], nil)
    point = b:GetPoint(1)
    T.eq(point, "TOP")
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

---------------------------------------------------------------------------
-- Options
---------------------------------------------------------------------------
T.test("options: registered in the AddOns menu, every box changes its setting", function()
    local w = H.LoggedIn()
    T.eq(#w.categories, 1)
    T.eq(w.categories[1].name, "Battle Ledger Forever")
    T.ok(w.categories[1].registered)
    w.ns.UI.OpenOptions()
    local panel = w.env.BattleLedgerForeverOptions
    T.ok(panel:IsShown())
    CheckGameText(w:VisibleText(panel), "options")
    T.ok(panel.withPvP:GetChecked())
    w:Click(panel.withPvP)
    T.eq(w.ns.db.settings.window.withPvP, false)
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
    for _, check in ipairs({ panel.withPvP, panel.pvpButton, panel.tagFlash, panel.capAlert, panel.useCommunity }) do
        T.ok(#w:TooltipText(w:Hover(check)) > 0)
        CheckTip(w, "option tooltip")
    end
    for _, button in ipairs({ panel.resetPositions, panel.importAgain, panel.forget, panel.export, panel.share,
        panel.clearCommunity, panel.counterReset }) do
        local tip = w:TooltipText(w:Hover(button))
        T.ok(tip:find("\n"), "a tooltip with an explanation")
    end
end)

T.test("options: the panel with the PvP tab, applied at once", function()
    local w = H.LoggedIn()
    local UI = w.ns.UI
    local pvp = PvPWindow(w)
    pvp:Show()
    T.ok(UI.IsShown())
    UI.OpenOptions()
    local panel = w.env.BattleLedgerForeverOptions
    w:Click(panel.withPvP)
    T.eq(w.ns.db.settings.window.withPvP, false)
    T.no(UI.IsShown(), "closed at once")
    w:Click(panel.withPvP)
    T.eq(w.ns.db.settings.window.withPvP, true)
    T.ok(UI.IsShown(), "opened at once")
    T.eq(UI.Mode(), "docked")
    -- Opened alone, it goes beside the PvP tab.
    UI.frame:Hide()
    pvp:Hide()
    UI.Show()
    T.eq(UI.Mode(), "alone")
    pvp:Show()
    w:Click(panel.withPvP)
    w:Click(panel.withPvP)
    T.eq(UI.Mode(), "docked")
    T.noErrors(w)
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
    local export = w.env.BattleLedgerForeverExport
    T.ok(export:IsShown())
    T.eq(export:GetFrameStrata(), "DIALOG", "above the options of the game")
    T.ok(export.native, "the game's window")
    w:Click(export.close)
    T.no(export:IsShown())
    w:Click(panel.share)
    T.ok(w.env.BattleLedgerForeverShare:IsShown())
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
