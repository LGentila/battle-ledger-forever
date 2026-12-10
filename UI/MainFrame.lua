-- Battle Ledger Forever: the main window, its tabs, and where it goes.
--
-- One window in the game's style. When the PvP tab of the character window
-- is open, the window is docked on its right, beside the column of tabs
-- (where the panel of Rank Points Forever was), and opens with it if the
-- player wants it (settings.window.withPvP, on by default). Elsewhere,
-- /blf, the minimap button and the key binding open it alone, movable.
--
-- Three tabs under the window. A tab is built the first time it is shown,
-- and only the visible tab is refreshed. Events arriving while the window
-- is open are grouped into one refresh that only changes texts: nothing is
-- rebuilt and the lists keep their place, so nothing moves or flickers.

local _, ns = ...
local UI = ns.UI

local WIDTH, HEIGHT = 460, 424 -- the height of the character window
local PAD, TOP = 12, 28 -- margins; room for the title bar
UI.CONTENT_WIDTH = WIDTH - 2 * PAD
UI.CONTENT_HEIGHT = HEIGHT - TOP - 10

local PVP_FRAME = "PVPRankFrame"
local TABS_FRAME = "CharacterFrameModeTabs"
local DEFAULT_POSITION = { "CENTER", "CENTER", 0, 40 }

local tabs, byId = {}, {}
local frame
local current
local mode = "alone" -- or "docked"

-- A tab: id, order, label, build(page), refresh(page), tick(page, count)
-- (called every second while the tab is visible, for the times shown).
function UI.RegisterTab(def)
    tabs[#tabs + 1] = def
    byId[def.id] = def
    table.sort(tabs, function(a, b)
        return a.order < b.order
    end)
end

local function ReportError(err)
    local handler = geterrorhandler and geterrorhandler()
    if handler then
        handler(err)
    end
end

local function Settings()
    return ns.db.settings.window
end

---------------------------------------------------------------------------
-- The PvP window
---------------------------------------------------------------------------
local pvp = {}
local pvpCallbacks = {}
local hooked = {}
local watcher

-- The frame chosen with /blf attach, else the PvP window of Forever.
local function PvPTarget()
    local forced = ns.db.settings.pvpButton.frame
    if forced then
        return UI.FrameByName(forced), forced, true
    end
    return UI.FrameByName(PVP_FRAME), PVP_FRAME, false
end

-- fn(frame, name, forced): called each time the PvP window is found, or
-- another frame is chosen.
function UI.OnPvPFrame(fn)
    pvpCallbacks[#pvpCallbacks + 1] = fn
end

-- The frame the window docks to, its name, and whether it was chosen with
-- /blf attach.
function UI.PvPFrame()
    return pvp.frame, pvp.name, pvp.forced
end

-- Where the docked window goes: on the right of the column of tabs of the
-- PvP window, as Rank Points Forever did; else on the right of the frame.
local function DockAnchor()
    if not pvp.forced and pvp.name == PVP_FRAME then
        local column = UI.FrameByName(TABS_FRAME)
        if column then
            return column, 2, 0
        end
        return pvp.frame, 68, -30
    end
    return pvp.frame, 4, 0
end

local function Dock()
    local target = pvp.frame
    frame:SetParent(target)
    frame:SetFrameStrata(target:GetFrameStrata())
    frame:SetFrameLevel(math.min((target:GetFrameLevel() or 1) + 50, 9000))
    local anchor, x, y = DockAnchor()
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", anchor, "TOPRIGHT", x, y)
    mode = "docked"
end

local function Undock()
    frame:SetParent(UIParent)
    frame:SetFrameStrata("HIGH")
    UI.PlaceSaved(frame, "main", DEFAULT_POSITION)
    mode = "alone"
end

local function PvPVisible()
    return pvp.frame ~= nil and pvp.frame:IsVisible()
end

-- The PvP tab opens: the window opens with it, docked, if wanted.
local function PvPShown()
    if not (ns.db and Settings().withPvP and #tabs > 0) then
        return
    end
    if frame and frame:IsShown() and mode == "alone" then
        Dock()
    end
    UI.ShowTab(Settings().tab)
end

-- The PvP tab closes: the docked window closes too. Hidden explicitly, else
-- it would still count as shown and Escape would close it instead of
-- opening the game menu.
local function PvPHidden()
    if frame and mode == "docked" then
        frame:Hide()
    end
end

local function Hook(target)
    if hooked[target] then
        return
    end
    hooked[target] = true
    target:HookScript("OnShow", function(self)
        if self == pvp.frame then
            PvPShown()
        end
    end)
    target:HookScript("OnHide", function(self)
        if self == pvp.frame then
            PvPHidden()
        end
    end)
end

local function Look()
    local target, name, forced = PvPTarget()
    if target and target ~= pvp.frame then
        pvp.frame, pvp.name, pvp.forced = target, name, forced
        Hook(target)
        ns.Log("ui", "PvP window found: %s", name)
        for _, fn in ipairs(pvpCallbacks) do
            local ok, err = pcall(fn, target, name, forced)
            if not ok then
                ReportError(err)
            end
        end
        if target:IsVisible() then
            PvPShown()
        end
    end
    return pvp.frame ~= nil
end

-- The PvP window may be created late, or only when its tab is first shown:
-- it is looked for every second until found.
function UI.WatchPvPFrame()
    if Look() or watcher then
        return
    end
    watcher = ns.NewTicker(1, function()
        if Look() and watcher then
            watcher:Cancel()
            watcher = nil
        end
    end)
end

-- /blf attach and /blf auto: the frame is looked for again.
function UI.ResetPvPFrame()
    if frame and mode == "docked" then
        frame:Hide()
        Undock()
    end
    pvp.frame, pvp.name, pvp.forced = nil, nil, nil
    UI.WatchPvPFrame()
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local function Create()
    frame = UI.Window("BattleLedgerForeverFrame", UIParent, WIDTH, HEIGHT, ns.TITLE)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:Hide()
    UI.Movable(frame, "main", function()
        return mode == "alone"
    end)
    UI.PlaceSaved(frame, "main", DEFAULT_POSITION)
    UI.CloseWithEscape("BattleLedgerForeverFrame")
    -- The close button while docked: no more opening with the PvP tab.
    frame.close:HookScript("OnClick", function()
        if mode == "docked" and ns.db then
            Settings().withPvP = false
        end
        frame:Hide()
    end)

    for i, def in ipairs(tabs) do
        local id = def.id
        local tab = UI.WindowTab(frame, i, def.label, function()
            if PlaySound and SOUNDKIT then
                ns.SafeCall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB)
            end
            UI.ShowTab(id)
        end)
        if i == 1 then
            tab:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", tab.native and 12 or 8, tab.native and 2 or -2)
        else
            tab:SetPoint("TOPLEFT", frame.Tabs[i - 1], "TOPRIGHT", tab.native and 3 or 4, 0)
        end
        def.index = i
    end

    frame.content = CreateFrame("Frame", nil, frame)
    frame.content:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -TOP)
    frame.content:SetSize(UI.CONTENT_WIDTH, UI.CONTENT_HEIGHT)
    frame.pages = {}

    frame:SetScript("OnHide", function()
        UI.CloseMenu()
    end)
    frame:SetScript("OnUpdate", function(self, elapsed)
        self.blfTick = (self.blfTick or 0) + elapsed
        if self.blfTick >= 1 then
            self.blfTick = 0
            self.blfTicks = (self.blfTicks or 0) + 1
            local def, page = byId[current], self.pages[current]
            if def and def.tick and page then
                local ok, err = pcall(def.tick, page, self.blfTicks)
                if not ok then
                    ReportError(err)
                end
            end
        end
    end)
    UI.OnReset(function()
        if mode == "alone" then
            UI.PlaceSaved(frame, "main", DEFAULT_POSITION)
        end
    end)
    UI.frame = frame
    return frame
end

-- Shows a tab. When the window was closed, it opens docked if the PvP tab
-- is open, else alone.
function UI.ShowTab(id)
    if not ns.db or #tabs == 0 then
        return
    end
    if not byId[id] then
        id = tabs[1].id
    end
    if not frame then
        Create()
    end
    if not frame:IsShown() then
        if PvPVisible() then
            Dock()
        elseif mode == "docked" then
            Undock()
        end
    end
    current = id
    Settings().tab = id
    UI.SelectWindowTab(frame, byId[id].index)
    for pageId, page in pairs(frame.pages) do
        page:SetShown(pageId == id)
    end
    if not frame.pages[id] then
        local page = CreateFrame("Frame", nil, frame.content)
        page:SetAllPoints(frame.content)
        frame.pages[id] = page
        local ok, err = pcall(byId[id].build, page)
        if not ok then
            ReportError(err)
        end
    end
    UI.CloseMenu()
    if not frame:IsShown() then
        frame:Show()
    end
    UI.Refresh()
end

-- Opened by the player (button, /blf, minimap, key): opened beside the PvP
-- tab, it will open with it again.
function UI.Show(id)
    if not ns.db then
        return
    end
    UI.ShowTab(id or Settings().tab)
    if mode == "docked" then
        Settings().withPvP = true
    end
end

-- Closed by the player: closed beside the PvP tab, it will not open with
-- it any more.
function UI.Hide()
    if frame and frame:IsShown() then
        if mode == "docked" and ns.db then
            Settings().withPvP = false
        end
        frame:Hide()
    end
end

function UI.Toggle()
    if frame and frame:IsShown() then
        UI.Hide()
    else
        UI.Show()
    end
end

-- The option "Open the panel with the PvP tab": applied at once when the
-- PvP tab is open.
function UI.SetWithPvP(on)
    if not ns.db then
        return
    end
    Settings().withPvP = on and true or false
    if on and PvPVisible() then
        if not (frame and frame:IsShown()) then
            UI.ShowTab(Settings().tab)
        elseif mode == "alone" then
            Dock()
        end
    elseif not on and frame and frame:IsShown() and mode == "docked" then
        frame:Hide()
    end
end

function UI.IsShown()
    return frame ~= nil and frame:IsShown()
end

-- "docked" or "alone".
function UI.Mode()
    return mode
end

function UI.CurrentTab()
    return current
end

function UI.Page(id)
    return frame and frame.pages[id]
end

-- Refreshes the visible tab.
function UI.Refresh()
    if not (frame and frame:IsShown() and ns.db) then
        return
    end
    local def, page = byId[current], frame.pages[current]
    if def and page and def.refresh then
        local ok, err = pcall(def.refresh, page)
        if not ok then
            ReportError(err)
        end
    end
end

-- Frequent events are grouped into one refresh.
function UI.RequestRefresh()
    if frame and frame:IsShown() then
        ns.Debounce("window", 0.3, UI.Refresh)
    end
end

for _, message in ipairs({
    "RANK_CHANGED", "MATCH_RECORDED", "MATCHES_CHANGED", "MATCH_STARTED", "MATCH_ENDED", "KILLS_CHANGED",
    "QUEUE_CHANGED", "QUEUE_POP", "QUEUE_ENDED", "QUEUE_ENTERED", "CTA_CHANGED", "CALENDAR_READY",
    "IMPORT_DONE", "COMMUNITY_CHANGED", "CHARACTER_READY",
}) do
    ns.Listen(message, UI.RequestRefresh)
end

ns.Listen("LOGIN", function()
    UI.WatchPvPFrame()
end)
