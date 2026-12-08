-- Battle Ledger Forever: the main window and its tabs.
--
-- One window, six tabs. A tab is built the first time it is shown, and only
-- the visible tab is refreshed. Events arriving while the window is open are
-- grouped into one refresh that only changes texts: nothing is rebuilt and
-- the lists keep their place, so nothing moves or flickers.

local _, ns = ...
local L = ns.L
local UI = ns.UI
local C = ns.COLORS

local WIDTH, HEIGHT = 680, 520
local TOP, BOTTOM = 62, 28 -- room for the title and tabs, and for the note
UI.CONTENT_WIDTH = WIDTH - 20
UI.CONTENT_HEIGHT = HEIGHT - TOP - BOTTOM

local tabs, byId = {}, {}
local frame
local current

-- A tab: id, order, label, tip, build(page), refresh(page), tick (refreshed
-- every few seconds while visible, for times shown as "for 3 min").
function UI.RegisterTab(def)
    tabs[#tabs + 1] = def
    byId[def.id] = def
    table.sort(tabs, function(a, b)
        return a.order < b.order
    end)
end

function UI.TabLabel(id)
    local def = byId[id]
    return def and def.label or id
end

local function Subtitle()
    if not ns.charKey then
        return ""
    end
    local name = ns.CharacterName(ns.charKey)
    local s = ns.Rank.GetState()
    if s and s.rank then
        return L.WINDOW_SUBTITLE:format(name, s.rank)
    end
    return name
end

local function ReportError(err)
    local handler = geterrorhandler and geterrorhandler()
    if handler then
        handler(err)
    end
end

local function Create()
    frame = UI.Panel("BattleLedgerForeverFrame", UIParent, WIDTH, HEIGHT)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:Hide()
    UI.Movable(frame, "main")
    UI.ApplyPosition(frame, "main", { "CENTER", "CENTER", 0, 40 })
    UI.CloseWithEscape("BattleLedgerForeverFrame")

    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -9)
    icon:SetTexture(ns.ICON)
    frame.title = UI.Text(frame, "GameFontNormalLarge")
    frame.title:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    frame.title:SetText(ns.TITLE)
    frame.subtitle = UI.Text(frame, "GameFontHighlight")
    frame.subtitle:SetPoint("LEFT", frame.title, "RIGHT", 10, 0)

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -2)
    frame.close = close
    frame.options = UI.Button(frame, L.OPTIONS, function()
        UI.OpenOptions()
    end, nil, 20)
    frame.options:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -34, -8)

    frame.tabButtons = {}
    local x = 10
    for _, def in ipairs(tabs) do
        local id = def.id
        local b = UI.TabButton(frame, def.label, function()
            UI.PlayClick(true)
            UI.ShowTab(id)
        end)
        b:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -34)
        x = x + b:GetWidth() + 4
        UI.SetTip(b, { def.label, def.tip })
        frame.tabButtons[id] = b
    end
    local line = frame:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -57)
    line:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -57)
    UI.SetColor(line, C.GOLD, 0.35)

    frame.content = CreateFrame("Frame", nil, frame)
    frame.content:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -TOP)
    frame.content:SetSize(UI.CONTENT_WIDTH, UI.CONTENT_HEIGHT)
    frame.pages = {}

    -- Values hidden by the game (secret values): the last ones are shown.
    frame.note = UI.Text(frame, "GameFontDisableSmall")
    frame.note:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 12, 10)
    frame.note:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 10)

    frame:SetScript("OnHide", function(self)
        UI.CloseMenu()
        -- Raised above the game's options when opened from them.
        self:SetFrameStrata("HIGH")
    end)
    frame:SetScript("OnUpdate", function(self, elapsed)
        self.blfTick = (self.blfTick or 0) + elapsed
        if self.blfTick >= 5 then
            self.blfTick = 0
            local def = byId[current]
            if def and def.tick then
                UI.Refresh()
            end
        end
    end)
    UI.frame = frame
    return frame
end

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
    current = id
    ns.db.settings.window.tab = id
    for tabId, b in pairs(frame.tabButtons) do
        b:SetSelected(tabId == id)
    end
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

function UI.Show()
    UI.ShowTab(ns.db and ns.db.settings.window.tab or "overview")
end

function UI.Hide()
    if frame then
        frame:Hide()
    end
end

function UI.Toggle()
    if frame and frame:IsShown() then
        frame:Hide()
    else
        UI.Show()
    end
end

function UI.IsShown()
    return frame ~= nil and frame:IsShown()
end

function UI.CurrentTab()
    return current
end

function UI.Page(id)
    return frame and frame.pages[id]
end

-- Refreshes the visible tab, the title and the note.
function UI.Refresh()
    if not (frame and frame:IsShown() and ns.db) then
        return
    end
    frame.subtitle:SetText(Subtitle())
    local def, page = byId[current], frame.pages[current]
    if def and page and def.refresh then
        local ok, err = pcall(def.refresh, page)
        if not ok then
            ReportError(err)
        end
    end
    local _, hidden = ns.Rank.GetState()
    frame.note:SetText((hidden or ns.Kills.hidden) and L.HIDDEN_VALUES or "")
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
