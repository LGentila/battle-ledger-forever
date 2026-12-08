-- Battle Ledger Forever: the minimap button, the button on the PvP window
-- and the entry of the game's add-on menu.
--
-- Minimap: no library; the button goes around the edge of the minimap and
-- its angle is saved. PvP window: a small button on PVPRankFrame, found the
-- way Honorable Kills Forever and Rank Points Forever find it (the frame may
-- be created late: it is looked for every second until found). It goes on
-- the right of the column of tabs, at the bottom: away from the panel of
-- Honorable Kills Forever (bottom left of the PvP window) and from the
-- panel of Rank Points Forever (on the right of the tabs, at the top).

local _, ns = ...
local L = ns.L
local UI = ns.UI
local C = ns.COLORS

local FormatNumber = ns.FormatNumber
local CANDIDATES = { "PVPRankFrame" }
local TABS_FRAME = "CharacterFrameModeTabs"
local DEFAULT_ANGLE = 200

local function FrameByName(name)
    local f = type(name) == "string" and _G[name]
    if type(f) == "table" and type(f.IsObjectType) == "function" and f:IsObjectType("Frame") then
        return f
    end
    return nil
end

---------------------------------------------------------------------------
-- Tooltips
---------------------------------------------------------------------------
-- Rank, weekly cap, kills of the day and queues: the minimap button and the
-- add-on menu.
local function SummaryTip()
    UI.TipTitle(ns.TITLE)
    local s = ns.Rank.GetState()
    if s and s.rank then
        if s.isMax then
            UI.TipLine(L.STATS_RANK_MAX:format(s.rank), C.WHITE)
        elseif s.remaining then
            UI.TipLine(L.MINIMAP_TIP_RANK:format(s.rank, FormatNumber(s.remaining), s.rank + 1), C.WHITE)
        end
        if not s.isMax and s.weekLeft then
            if s.capped then
                UI.TipLine(L.PVP_CAP_DONE:format(ns.FormatTime(ns.SecondsUntilWeeklyReset())), C.ORANGE)
            else
                UI.TipLine(L.MINIMAP_TIP_CAP:format(FormatNumber(s.weekLeft)), C.WHITE)
            end
        end
    else
        UI.TipLine(L.STATS_NO_RANK, C.GREY)
    end
    local kills = ns.Kills.Collect()
    UI.TipLine(L.MINIMAP_TIP_KILLS:format(FormatNumber(kills.today)), C.WHITE)
    for _, q in ipairs(ns.Queue.Current()) do
        local value
        if q.status == "confirm" then
            value = L.TAG_TITLE
        else
            value = ns.FormatClock(math.max(time() - (q.since or time()), 0))
        end
        UI.TipLine(L.MINIMAP_TIP_QUEUE:format(q.name or L.UNKNOWN, value), C.GREEN)
    end
end
UI.SummaryTip = SummaryTip

-- The panel of Rank Points Forever, in a tooltip: points of each
-- battleground, matches for the next rank, weekly cap, Call to Arms.
local function PvPTip()
    UI.TipTitle(ns.TITLE)
    local v = ns.Stats.RankView()
    local s = v.state
    if s and s.rank then
        if s.isMax then
            UI.TipLine(L.STATS_RANK_MAX:format(s.rank), C.WHITE)
        elseif s.remaining then
            UI.TipLine(L.MINIMAP_TIP_RANK:format(s.rank, FormatNumber(s.remaining), s.rank + 1), C.WHITE)
        end
    else
        UI.TipLine(L.STATS_NO_RANK, C.GREY)
    end
    if #v.rows > 0 then
        UI.TipGap()
        local head = (s and s.rank and not s.isMax) and L.PVP_TIP_HEAD:format(s.rank + 1) or L.PVP_TIP_HEAD_MAX
        UI.TipLine(head, C.GOLD)
        for _, row in ipairs(v.rows) do
            local right = FormatNumber(row.win) .. " / " .. FormatNumber(row.loss)
            local need = UI.NeedText(row)
            if need ~= L.DASH then
                right = right .. "    " .. need
            end
            local leftColor = row.isHoliday and C.GOLD or (v.bestSet[row] and C.GREEN or C.WHITE)
            if not row.canEnter then
                leftColor = C.GREY
            end
            local measured = row.winSrc == "measured" and row.lossSrc == "measured"
            UI.TipDouble(UI.BGLabel(row.name, row.isHoliday), right, leftColor, measured and C.WHITE or C.GREY)
        end
    end
    UI.TipGap()
    if s and not s.isMax and s.weekLeft then
        if s.capped then
            UI.TipLine(L.PVP_CAP_DONE:format(ns.FormatTime(ns.SecondsUntilWeeklyReset())), C.ORANGE)
        else
            UI.TipLine(L.PVP_CAP_LINE:format(FormatNumber(s.weekLeft)), C.WHITE)
        end
    end
    if v.holiday then
        UI.TipLine(L.CTA_NOW:format(v.holiday.name, ns.BG.SourceText(v.holidaySource)), C.GOLD)
    else
        UI.TipLine(L.CTA_NOW_NONE, C.GREY)
    end
    UI.TipLine(L.RANKS_LEGEND, C.GREY)
    UI.TipLine(L.PVP_TIP_CLICK, C.GREY)
    UI.TipLine(L.PVP_TIP_MOVE, C.GREY)
end
UI.PvPTip = PvPTip

---------------------------------------------------------------------------
-- Minimap button
---------------------------------------------------------------------------
local minimapButton

local function MinimapSettings()
    return ns.db.settings.minimap
end

local function PlaceMinimapButton()
    if not minimapButton then
        return
    end
    local angle = math.rad(tonumber(MinimapSettings().angle) or DEFAULT_ANGLE)
    local radius = (Minimap:GetWidth() or 140) / 2 + 10
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

-- The angle of the cursor around the center of the minimap, in degrees.
local function CursorAngle()
    local mx, my = Minimap:GetCenter()
    local px, py = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale() or 1
    if not (mx and my and px and py) then
        return nil
    end
    if scale <= 0 then
        scale = 1
    end
    return math.deg(math.atan2(py / scale - my, px / scale - mx)) % 360
end

local function CreateMinimapButton()
    if minimapButton or not Minimap then
        return minimapButton
    end
    local b = CreateFrame("Button", "BattleLedgerForeverMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local background = b:CreateTexture(nil, "BACKGROUND")
    background:SetSize(20, 20)
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    background:SetPoint("TOPLEFT", b, "TOPLEFT", 7, -5)
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(17, 17)
    icon:SetTexture(ns.ICON)
    icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    icon:SetPoint("TOPLEFT", b, "TOPLEFT", 7, -6)
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
    b.icon = icon

    b:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            UI.OpenOptions()
        else
            UI.Toggle()
        end
    end)
    b:SetScript("OnDragStart", function(self)
        UI.HideTip()
        self:SetScript("OnUpdate", function()
            local angle = CursorAngle()
            if angle then
                MinimapSettings().angle = math.floor(angle + 0.5)
                PlaceMinimapButton()
            end
        end)
    end)
    b:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)
    UI.SetTip(b, function()
        SummaryTip()
        UI.TipGap()
        UI.TipLine(L.MINIMAP_TIP_CLICK, C.GREY)
        UI.TipLine(L.MINIMAP_TIP_DRAG, C.GREY)
    end, "ANCHOR_LEFT")
    minimapButton = b
    PlaceMinimapButton()
    return b
end

function UI.UpdateMinimapButton()
    if not ns.db then
        return
    end
    if MinimapSettings().shown then
        local b = CreateMinimapButton()
        if b then
            PlaceMinimapButton()
            b:Show()
        end
    elseif minimapButton then
        minimapButton:Hide()
    end
end

function UI.MinimapButton()
    return minimapButton
end

---------------------------------------------------------------------------
-- Button on the PvP window
---------------------------------------------------------------------------
local pvpButton
local attached, attachedName
local hooked = {}
local watcher

local function PvPSettings()
    return ns.db.settings.pvpButton
end

-- Where the button goes: on the right of the tabs when it is on the PvP
-- window of Forever, else on the right of the chosen frame.
local function Anchor()
    if attachedName == CANDIDATES[1] and not PvPSettings().frame then
        local tabs = FrameByName(TABS_FRAME)
        if tabs then
            return tabs, "BOTTOMLEFT", "BOTTOMRIGHT", 2, 0
        end
    end
    return attached, "TOPLEFT", "TOPRIGHT", 4, -30
end

local function PositionKey()
    return "pvp:" .. tostring(attachedName)
end

local function PlacePvPButton()
    if not (pvpButton and attached) then
        return
    end
    local anchor, point, relativePoint, x, y = Anchor()
    local pos = ns.db.positions[PositionKey()]
    pvpButton:ClearAllPoints()
    if type(pos) == "table" and tonumber(pos.x) and tonumber(pos.y) then
        pvpButton:SetPoint("TOPLEFT", anchor, "TOPLEFT", pos.x, pos.y)
    else
        pvpButton:SetPoint(point, anchor, relativePoint, x, y)
    end
end

local function CreatePvPButton()
    if pvpButton then
        return pvpButton
    end
    local b = CreateFrame("Button", "BattleLedgerForeverPvPButton", UIParent, UI.BACKDROP_TEMPLATE)
    b:SetSize(28, 28)
    UI.Backdrop(b, 0.8)
    b:SetMovable(true)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", b, "TOPLEFT", 4, -4)
    icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -4, 4)
    icon:SetTexture(ns.ICON)
    icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    local highlight = b:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints(icon)
    UI.SetColor(highlight, C.WHITE, 0.2)
    b.icon = icon
    b:SetScript("OnClick", function()
        UI.Toggle()
    end)
    b:SetScript("OnDragStart", function(self)
        if IsShiftKeyDown() and attached then
            self.blfMoving = true
            UI.HideTip()
            self:StartMoving()
        end
    end)
    b:SetScript("OnDragStop", function(self)
        if not self.blfMoving then
            return
        end
        self.blfMoving = false
        self:StopMovingOrSizing()
        if self.SetUserPlaced then
            self:SetUserPlaced(false)
        end
        local anchor = Anchor()
        local left, top = self:GetLeft(), self:GetTop()
        local anchorLeft, anchorTop = anchor:GetLeft(), anchor:GetTop()
        if left and top and anchorLeft and anchorTop then
            ns.db.positions[PositionKey()] = {
                x = math.floor(left - anchorLeft + 0.5), y = math.floor(top - anchorTop + 0.5),
            }
        end
        PlacePvPButton()
    end)
    UI.SetTip(b, PvPTip)
    b:Hide()
    pvpButton = b
    return b
end

-- The frame to attach to: the one chosen with /blf attach, else the PvP
-- window of Forever.
local function Target()
    local forced = PvPSettings().frame
    if forced then
        return FrameByName(forced), forced
    end
    for _, name in ipairs(CANDIDATES) do
        local f = FrameByName(name)
        if f then
            return f, name
        end
    end
    return nil
end

local function Attach()
    if not ns.db then
        return
    end
    local b = CreatePvPButton()
    if not PvPSettings().shown then
        b:Hide()
        return
    end
    local target, name = Target()
    if not target then
        return
    end
    if target ~= attached then
        attached, attachedName = target, name
        b:SetParent(target)
        b:SetFrameStrata(target:GetFrameStrata())
        b:SetFrameLevel(math.min((target:GetFrameLevel() or 1) + 50, 9000))
        if not hooked[target] then
            hooked[target] = true
            target:HookScript("OnShow", PlacePvPButton)
        end
        ns.Log("ui", "PvP button attached to %s", name)
    end
    PlacePvPButton()
    b:Show()
end

local function Detach()
    attached, attachedName = nil, nil
    if pvpButton then
        pvpButton:Hide()
        pvpButton:SetParent(UIParent)
    end
end

local function IsOnPreferredFrame()
    return attachedName ~= nil and attachedName == (PvPSettings().frame or CANDIDATES[1])
end

-- The PvP window may be created late, or only when its tab is first shown:
-- until the button is on it, it is looked for every second.
local function WatchForTarget()
    Attach()
    if watcher or IsOnPreferredFrame() or not PvPSettings().shown then
        return
    end
    watcher = ns.NewTicker(1, function()
        Attach()
        if IsOnPreferredFrame() or not PvPSettings().shown then
            watcher:Cancel()
            watcher = nil
        end
    end)
end

function UI.UpdatePvPButton()
    if not ns.db then
        return
    end
    if PvPSettings().shown then
        WatchForTarget()
    elseif pvpButton then
        pvpButton:Hide()
    end
end

-- /blf attach <FrameName>: the button goes on that frame. Returns the
-- message to print.
function UI.SetPvPFrame(name)
    if type(name) ~= "string" or name == "" then
        return false, L.ATTACH_ARG
    end
    if not FrameByName(name) then
        return false, L.ATTACH_ERR:format(name)
    end
    PvPSettings().frame = name
    Detach()
    WatchForTarget()
    return true, L.ATTACH_OK:format(name)
end

-- /blf auto: the PvP window of Forever is looked for again.
function UI.AutoPvPFrame()
    PvPSettings().frame = nil
    Detach()
    WatchForTarget()
    if attached then
        return L.AUTO_DONE
    end
    return L.AUTO_DONE .. " " .. L.PVP_NOT_FOUND
end

function UI.PvPButton()
    return pvpButton, attachedName
end

---------------------------------------------------------------------------
-- The game's add-on menu (if the client has it: to be checked in the game)
---------------------------------------------------------------------------
function BattleLedgerForever_OnAddonCompartmentClick(_, button)
    if not ns.db then
        return
    end
    if button == "RightButton" then
        UI.OpenOptions()
    else
        UI.Toggle()
    end
end

function BattleLedgerForever_OnAddonCompartmentEnter(_, owner)
    if not ns.db then
        return
    end
    local frame = type(owner) == "table" and owner.IsObjectType and owner or UIParent
    GameTooltip:SetOwner(frame, "ANCHOR_LEFT")
    SummaryTip()
    UI.TipGap()
    UI.TipLine(L.MINIMAP_TIP_CLICK, C.GREY)
    GameTooltip:Show()
end

function BattleLedgerForever_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
ns.Listen("LOGIN", function()
    UI.UpdateMinimapButton()
    UI.UpdatePvPButton()
end)

UI.OnReset(function()
    if not ns.db then
        return
    end
    MinimapSettings().angle = DEFAULT_ANGLE
    PlaceMinimapButton()
    PlacePvPButton()
end)
