-- Battle Ledger Forever: the minimap button, the button on the PvP window
-- and the entry of the game's add-on menu.
--
-- Minimap: no library; the button goes around the edge of the minimap and
-- its angle is saved. PvP window: a small button on PVPRankFrame (found by
-- the main window, see UI.OnPvPFrame) that opens or closes the docked
-- window. It goes under the column of tabs: the docked window takes the
-- place on their right, and the panel of Honorable Kills Forever is at the
-- bottom left of the PvP window.

local _, ns = ...
local L = ns.L
local UI = ns.UI
local C = ns.COLORS

local FormatNumber = ns.FormatNumber
local PVP_FRAME = "PVPRankFrame"
local TABS_FRAME = "CharacterFrameModeTabs"
local DEFAULT_ANGLE = 200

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
local attached, attachedName, attachedForced
local hooked = {}

local function PvPSettings()
    return ns.db.settings.pvpButton
end

-- Where the button goes: under the column of tabs of the PvP window of
-- Forever, else in the top right corner of the chosen frame.
local function Anchor()
    if attachedName == PVP_FRAME and not attachedForced then
        local tabs = UI.FrameByName(TABS_FRAME)
        if tabs then
            return tabs, "TOP", "BOTTOM", 0, -4
        end
    end
    return attached, "TOPRIGHT", "TOPRIGHT", -8, -30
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

function UI.UpdatePvPButton()
    if not ns.db then
        return
    end
    local b = CreatePvPButton()
    if PvPSettings().shown and attached then
        PlacePvPButton()
        b:Show()
    else
        b:Hide()
    end
end

-- The main window found the PvP window (or the frame chosen with /blf
-- attach): the button goes on it.
UI.OnPvPFrame(function(target, name, forced)
    if not ns.db then
        return
    end
    local b = CreatePvPButton()
    attached, attachedName, attachedForced = target, name, forced
    b:SetParent(target)
    b:SetFrameStrata(target:GetFrameStrata())
    b:SetFrameLevel(math.min((target:GetFrameLevel() or 1) + 50, 9000))
    if not hooked[target] then
        hooked[target] = true
        target:HookScript("OnShow", PlacePvPButton)
    end
    ns.Log("ui", "PvP button attached to %s", name)
    UI.UpdatePvPButton()
end)

local function Detach()
    attached, attachedName, attachedForced = nil, nil, nil
    if pvpButton then
        pvpButton:Hide()
        pvpButton:SetParent(UIParent)
    end
end

-- /blf attach <FrameName>: the button and the docked window go on that
-- frame. Returns the message to print.
function UI.SetPvPFrame(name)
    if type(name) ~= "string" or name == "" then
        return false, L.ATTACH_ARG
    end
    if not UI.FrameByName(name) then
        return false, L.ATTACH_ERR:format(name)
    end
    PvPSettings().frame = name
    Detach()
    UI.ResetPvPFrame()
    return true, L.ATTACH_OK:format(name)
end

-- /blf auto: the PvP window of Forever is looked for again.
function UI.AutoPvPFrame()
    PvPSettings().frame = nil
    Detach()
    UI.ResetPvPFrame()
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
