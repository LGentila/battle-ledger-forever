-- Battle Ledger Forever: pieces shared by the windows.
--
-- Only templates known to exist on WoW Forever are used. The ones Honorable
-- Kills Forever and Rank Points Forever use: BackdropTemplate,
-- UIPanelButtonTemplate, UICheckButtonTemplate, UIPanelScrollFrameTemplate
-- and UIPanelCloseButton. And the game's own window templates, checked in
-- the game on 2026-12-09: ButtonFrameTemplate (the window), InsetFrameTemplate
-- (the dark boxes), PanelTabButtonTemplate (the tabs under the window) and
-- WowStyle1DropdownTemplate (the dropdowns), with the game's menus
-- (MenuUtil). Each of these is still created in a pcall: if one is missing,
-- the old drawing with plain frames and textures is used instead. The
-- windows wear the brown of the game's character window (its art, found in
-- the game's code), or a plain brown when the game lacks it. Nothing is
-- protected: every window opens in combat too.

local _, ns = ...
local L = ns.L

local UI = {}
ns.UI = UI

local C = ns.COLORS
local BACKDROP_TEMPLATE = BackdropTemplateMixin and "BackdropTemplate" or nil
UI.BACKDROP_TEMPLATE = BACKDROP_TEMPLATE

UI.BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

---------------------------------------------------------------------------
-- Colors and texts
---------------------------------------------------------------------------
function UI.SetColor(texture, color, alpha)
    local a = alpha or color[4] or 1
    if texture.SetColorTexture then
        texture:SetColorTexture(color[1], color[2], color[3], a)
    else
        texture:SetTexture(color[1], color[2], color[3], a)
    end
end

function UI.TextColor(fs, color)
    color = color or C.WHITE
    fs:SetTextColor(color[1], color[2], color[3])
end

function UI.Text(parent, font, color, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    fs:SetJustifyH(justify or "LEFT")
    if color then
        UI.TextColor(fs, color)
    end
    return fs
end

-- A text of fixed width on one line: when too long, the game shortens it.
function UI.Cell(parent, width, justify, font)
    local fs = UI.Text(parent, font, nil, justify)
    fs:SetWidth(width)
    if fs.SetWordWrap then
        fs:SetWordWrap(false)
    end
    return fs
end

function UI.Set(fs, text, color)
    fs:SetText(text or "")
    if color then
        UI.TextColor(fs, color)
    end
end

-- A battleground name, with the star of the Call to Arms.
function UI.BGLabel(name, isHoliday)
    name = name or L.UNKNOWN
    if isHoliday then
        return ns.STAR .. " " .. name
    end
    return name
end

-- A character's name and the color of its class.
function UI.CharacterLabel(key)
    local entry = ns.db and type(key) == "string" and ns.db.characters[key]
    local class = type(entry) == "table" and entry.class or nil
    return ns.CharacterName(key), ns.ClassColor(class)
end

-- White for a measured value, grey for an estimate.
function UI.SourceColor(source)
    return source == "measured" and C.WHITE or C.GREY
end

-- Where a value comes from, for the tooltips.
function UI.SourceText(source, count, detail)
    count = tonumber(count) or 0
    if source == "measured" then
        return L.SRC_MEASURED:format(math.min(count, 3), count)
    elseif source == "community" then
        return L.SRC_COMMUNITY:format(count, tonumber(detail) or 0)
    elseif source == "default" then
        local label = type(detail) == "string" and L["SEED_" .. detail:upper()] or L.UNKNOWN
        if count > 0 then
            return L.SRC_DEFAULT_COUNT:format(label, count)
        end
        return L.SRC_DEFAULT:format(label)
    elseif source == "forum" then
        return L.SRC_FORUM
    end
    return L.SRC_ESTIMATE
end

-- "1.6" or "1,6", then whole numbers from 10.
function UI.FormatDecimal(n)
    n = ns.Number(n)
    if not n then
        return "-"
    elseif math.abs(n) >= 10 then
        return ns.FormatNumber(n)
    end
    local s = string.format("%.1f", n)
    if ns.localeName == "frFR" then
        s = s:gsub("%.", ",")
    end
    return s
end

-- A day key ("2026-12-08") in the short date format of the language.
function UI.DayText(day)
    local y, m, d = tostring(day or ""):match("^(%d+)%-(%d+)%-(%d+)$")
    if not y then
        return tostring(day or "-")
    end
    local t = time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 })
    return date(L.DATE_DAY, t)
end

-- A date read in the calendar ("2026-12-04 07:00") in the date format of
-- the language.
function UI.CalendarText(text)
    local y, m, d, hh, mm = tostring(text or ""):match("^(%d+)%-(%d+)%-(%d+) (%d+):(%d+)$")
    if not y then
        return tostring(text or "-")
    end
    local t = time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = tonumber(hh),
        min = tonumber(mm) })
    return date(L.DATE_FORMAT, t)
end

---------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------
function UI.Backdrop(frame, alpha, border)
    if frame.SetBackdrop then
        frame:SetBackdrop(UI.BACKDROP)
        frame:SetBackdropColor(0, 0, 0, alpha or 0.85)
        border = border or C.GOLD
        frame:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 0.9)
    end
end

function UI.Panel(name, parent, width, height)
    local f = CreateFrame("Frame", name, parent or UIParent, BACKDROP_TEMPLATE)
    f:SetSize(width, height)
    UI.Backdrop(f)
    return f
end

-- A frame of the game by its name, or nil.
function UI.FrameByName(name)
    local f = type(name) == "string" and _G[name]
    if type(f) == "table" and type(f.IsObjectType) == "function" and f:IsObjectType("Frame") then
        return f
    end
    return nil
end

-- Escape closes the window.
function UI.CloseWithEscape(name)
    if type(UISpecialFrames) == "table" then
        for _, existing in ipairs(UISpecialFrames) do
            if existing == name then
                return
            end
        end
        table.insert(UISpecialFrames, name)
    end
end

---------------------------------------------------------------------------
-- Tooltips
---------------------------------------------------------------------------
function UI.HideTip()
    GameTooltip:Hide()
end

function UI.TipTitle(text)
    GameTooltip:SetText(text or "", 1, 1, 1)
end

function UI.TipLine(text, color, noWrap)
    color = color or C.SOFT
    GameTooltip:AddLine(text, color[1], color[2], color[3], not noWrap)
end

function UI.TipDouble(left, right, leftColor, rightColor)
    leftColor, rightColor = leftColor or C.GOLD, rightColor or C.WHITE
    GameTooltip:AddDoubleLine(left, right, leftColor[1], leftColor[2], leftColor[3],
        rightColor[1], rightColor[2], rightColor[3])
end

function UI.TipGap()
    GameTooltip:AddLine(" ")
end

-- Shows the tooltip set with SetTip: a function that adds the lines, or a
-- list { title, line, ... }.
local function ShowTip(owner)
    local tip = owner.blfTip
    if type(tip) == "function" then
        GameTooltip:SetOwner(owner, owner.blfTipAnchor or "ANCHOR_RIGHT")
        tip(owner)
        GameTooltip:Show()
    elseif type(tip) == "table" and tip[1] then
        GameTooltip:SetOwner(owner, owner.blfTipAnchor or "ANCHOR_RIGHT")
        UI.TipTitle(tip[1])
        for i = 2, #tip do
            UI.TipLine(tip[i])
        end
        GameTooltip:Show()
    end
end
UI.ShowTip = ShowTip

-- Hooked rather than set, so that templates keep their own scripts.
function UI.SetTip(widget, tip, anchor)
    widget.blfTip, widget.blfTipAnchor = tip, anchor
    if not widget.blfTipHooked then
        widget.blfTipHooked = true
        if not widget:IsMouseEnabled() then
            widget:EnableMouse(true)
        end
        widget:HookScript("OnEnter", ShowTip)
        widget:HookScript("OnLeave", UI.HideTip)
    end
end

---------------------------------------------------------------------------
-- Buttons and boxes
---------------------------------------------------------------------------
function UI.FitButton(button, minWidth)
    local width = button:GetTextWidth() or 0
    button:SetWidth(math.max(minWidth or 40, math.ceil(width) + 24))
end

function UI.Button(parent, text, onClick, width, height)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetHeight(height or 22)
    b:SetText(text or "")
    if width then
        b:SetWidth(width)
    else
        UI.FitButton(b)
    end
    if onClick then
        b:SetScript("OnClick", onClick)
    end
    -- Its tooltip still explains why it is disabled.
    if b.SetMotionScriptsWhileDisabled then
        b:SetMotionScriptsWhileDisabled(true)
    end
    return b
end

-- A button that asks "Confirm?" on the first click and acts on the second
-- one, within 5 seconds.
function UI.ConfirmButton(parent, text, onConfirm, height)
    local b = UI.Button(parent, L.BTN_CONFIRM, nil, nil, height)
    local confirmWidth = b:GetWidth()
    b:SetText(text)
    UI.FitButton(b, confirmWidth)
    b.blfText = text
    function b:Disarm()
        self.blfArmed = nil
        self:SetText(self.blfText)
    end
    b:SetScript("OnClick", function(self)
        if self.blfArmed then
            self:Disarm()
            onConfirm(self)
            return
        end
        self.blfArmed = true
        self:SetText(L.BTN_CONFIRM)
        local token = {}
        self.blfToken = token
        ns.After(5, function()
            if self.blfToken == token and self.blfArmed then
                self:Disarm()
            end
        end)
    end)
    return b
end

function UI.PlayClick(on)
    if PlaySound and SOUNDKIT then
        ns.SafeCall(PlaySound, on and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
            or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
    end
end

-- Clicking the label ticks the box too.
function UI.SetCheckLabel(check, text)
    check.label:SetText(text)
    check:SetHitRectInsets(0, -(check.label:GetStringWidth() + 4), 0, 0)
end

function UI.Check(parent, text, onClick, tip)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetSize(24, 24)
    -- The template's own label differs between game versions: ours is used.
    local templateText = check.Text or check.text
    if templateText then
        templateText:SetText("")
        templateText:Hide()
    end
    check.label = check:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    check.label:SetPoint("LEFT", check, "RIGHT", 2, 1)
    UI.SetCheckLabel(check, text)
    check:SetScript("OnClick", function(self)
        local checked = self:GetChecked() and true or false
        UI.PlayClick(checked)
        if onClick then
            onClick(checked, self)
        end
    end)
    if tip then
        UI.SetTip(check, function(self)
            UI.TipTitle(self.label:GetText())
            UI.TipLine(tip)
        end)
    end
    return check
end

function UI.SetCheckEnabled(check, enabled)
    check:SetEnabled(enabled)
    UI.TextColor(check.label, enabled and C.WHITE or C.GREY)
end

-- A flat button: the tabs under the window when the game's tab template
-- is missing.
function UI.TabButton(parent, text, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(22)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints(b)
    b.mark = b:CreateTexture(nil, "ARTWORK")
    b.mark:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 2, 0)
    b.mark:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 0)
    b.mark:SetHeight(2)
    UI.SetColor(b.mark, C.GOLD)
    local highlight = b:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints(b)
    UI.SetColor(highlight, C.WHITE, 0.08)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("CENTER", b, "CENTER", 0, 1)
    function b:SetLabel(label)
        self.text:SetText(label)
        self:SetWidth(math.max(36, math.ceil(self.text:GetStringWidth()) + 20))
    end
    function b:SetSelected(on)
        self.selected = on and true or false
        UI.SetColor(self.bg, on and C.GOLD or C.WHITE, on and 0.2 or 0.06)
        self.mark:SetShown(self.selected)
        UI.TextColor(self.text, on and C.WHITE or C.GOLD)
    end
    b:SetLabel(text)
    b:SetSelected(false)
    if onClick then
        b:SetScript("OnClick", onClick)
    end
    return b
end

-- A button showing "Label: value" that goes to the next value on each click
-- (right click: the previous one). options: { { value, text }, ... } or a
-- function returning that list.
function UI.Cycle(parent, format, options, get, set, tip)
    local b = UI.Button(parent, "", nil, nil, 20)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local function List()
        if type(options) == "function" then
            return options()
        end
        return options
    end
    local function Index(list)
        local value = get()
        for i, option in ipairs(list) do
            if option.value == value then
                return i
            end
        end
        return 1
    end
    function b:Refresh()
        local list = List()
        local option = list[Index(list)]
        self:SetText(format:format(option and option.text or L.UNKNOWN))
        UI.FitButton(self, 60)
    end
    b:SetScript("OnClick", function(self, button)
        local list = List()
        if #list == 0 then
            return
        end
        local i = Index(list) + (button == "RightButton" and -1 or 1)
        if i > #list then
            i = 1
        elseif i < 1 then
            i = #list
        end
        UI.PlayClick(true)
        set(list[i].value)
        self:Refresh()
    end)
    UI.SetTip(b, function(self)
        UI.TipTitle(self:GetText())
        if tip then
            UI.TipLine(tip)
        end
        UI.TipLine(L.FILTER_TIP, C.GREY)
    end)
    b:Refresh()
    return b
end

-- "5 W / 20 L": wins (or wins and losses) for the next rank, as Rank Points
-- Forever shows them.
function UI.NeedText(row)
    if not row.winsNeeded then
        return L.DASH
    elseif row.winsNeeded == 1 and row.lossesNeeded == 1 then
        return L.NEED_ANY
    elseif row.lossesNeeded then
        return L.NEED_BOTH:format(row.winsNeeded, row.lossesNeeded)
    end
    return L.NEED_WINS:format(row.winsNeeded)
end

---------------------------------------------------------------------------
-- The game's window templates
---------------------------------------------------------------------------
-- UI.templates[name]: true when the template was used, false when it is
-- missing (then the old drawing is used), for /blf check.
UI.templates = {}

-- Asks the game whether it knows a template, when it can tell.
local function KnowsTemplate(name)
    if type(C_XMLUtil) == "table" and type(C_XMLUtil.GetTemplateInfo) == "function" then
        local ok, info = pcall(C_XMLUtil.GetTemplateInfo, name)
        if ok and info == nil then
            return false
        end
    end
    return true
end

-- A frame made from one of the game's templates, or nil when the template
-- is missing: the caller then draws its own.
function UI.FromTemplate(frameType, name, parent, template)
    if UI.templates[template] == false or not KnowsTemplate(template) then
        UI.templates[template] = false
        return nil
    end
    local ok, frame = pcall(CreateFrame, frameType, name, parent, template)
    if ok and type(frame) == "table" then
        UI.templates[template] = true
        return frame
    end
    UI.templates[template] = false
    ns.Log("ui", "template %s missing: %s", template, tostring(frame))
    return nil
end

-- Calls a function of the game when it exists, without letting an error
-- through. Returns true when it ran.
local function TryGame(name, ...)
    local fn = _G[name]
    return type(fn) == "function" and pcall(fn, ...) or false
end

---------------------------------------------------------------------------
-- The game's art
---------------------------------------------------------------------------
-- UI.art[name]: true when the game's art (an atlas) is used, false when it
-- is missing (then a plain color is used), for /blf check.
UI.art = {}

-- The brown of the character window around the PvP tab: the background of
-- its left pane, in the game's code (CharacterFrame.xml of
-- Blizzard_UIPanels_Game/Camelot). The windows use it instead of the grey
-- rock of ButtonFrameTemplate, to look like a part of the PvP tab.
UI.WINDOW_ART = "UI-Character-Info-General-BG"

-- The same brown, as a plain color, when the game does not have the art
-- (the average color of that pane), and how dark the boxes make it.
local WINDOW_COLOR = { 0.16, 0.11, 0.06 }
local INSET_SHADE = 0.45

-- Puts the game's art on a texture. False, and nothing changed, when the
-- game does not have it: SetAtlas would draw nothing.
function UI.SetArt(texture, name)
    if UI.art[name] == nil then
        local ok, info = false, nil
        if type(C_Texture) == "table" and type(C_Texture.GetAtlasInfo) == "function" then
            ok, info = pcall(C_Texture.GetAtlasInfo, name)
        end
        UI.art[name] = ok and type(info) == "table"
        if not UI.art[name] then
            ns.Log("ui", "art %s missing", name)
        end
    end
    if UI.art[name] and pcall(texture.SetAtlas, texture, name) then
        return true
    end
    UI.art[name] = false
    return false
end

-- The brown background of a window, from under the title bar to the border,
-- in place of the template's grey rock (or of the backdrop's black). Below
-- the boxes, whose background is on sublevel -5 of the same frame level.
local function PaintWindow(f)
    local bg = f:CreateTexture(nil, "BACKGROUND", nil, -7)
    if f.native then
        bg:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -21)
        bg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
        if type(f.Bg) == "table" and f.Bg.Hide then
            f.Bg:Hide()
        end
    else
        bg:SetPoint("TOPLEFT", f, "TOPLEFT", 3, -3)
        bg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -3, 3)
        if f.SetBackdropColor then
            f:SetBackdropColor(0, 0, 0, 0)
        end
    end
    if not UI.SetArt(bg, UI.WINDOW_ART) then
        UI.SetColor(bg, WINDOW_COLOR)
    end
    f.windowBg = bg
end

function UI.SetWindowTitle(f, title)
    if f.native then
        if type(f.SetTitle) == "function" and pcall(f.SetTitle, f, title) then
            return
        end
        local fs = f.TitleText or (f.TitleContainer and f.TitleContainer.TitleText)
        if type(fs) == "table" and fs.SetText then
            fs:SetText(title)
            return
        end
    end
    if not f.titleText then
        f.titleText = UI.Text(f, "GameFontNormal", nil, "CENTER")
        f.titleText:SetPoint("TOP", f, "TOP", 0, f.native and -5 or -9)
    end
    f.titleText:SetText(title)
end

-- A window in the game's style: frame, title bar, close button, and the
-- brown of the character window. No portrait, no button bar, no big inset:
-- each block has its own. f.native says whether the game's template is
-- used; f.close is the close button.
function UI.Window(name, parent, width, height, title)
    local f = UI.FromTemplate("Frame", name, parent, "ButtonFrameTemplate")
    if f then
        f.native = true
        TryGame("ButtonFrameTemplate_HidePortrait", f)
        TryGame("ButtonFrameTemplate_HideButtonBar", f)
        TryGame("ButtonFrameTemplate_HideAttic", f)
        for _, key in ipairs({ "Inset", "PortraitContainer" }) do
            local part = f[key]
            if type(part) == "table" and part.Hide then
                part:Hide()
            end
        end
        f.close = f.CloseButton
    end
    if not (f and type(f.close) == "table") then
        f = f or UI.Panel(name, parent, width, height)
        f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
    end
    f:SetSize(width, height)
    PaintWindow(f)
    UI.SetWindowTitle(f, title or ns.TITLE)
    return f
end

-- A dark box, as in the game's windows: the border of the game's box, and
-- a shade of the window's brown inside (not the template's grey marble).
-- Texts go on the box itself or on its children: a frame drawn below it
-- would be hidden by its background.
function UI.Inset(parent)
    local f = UI.FromTemplate("Frame", nil, parent, "InsetFrameTemplate")
    if f then
        f.native = true
        if type(f.Bg) == "table" and f.Bg.SetColorTexture then
            UI.SetColor(f.Bg, { 0, 0, 0 }, INSET_SHADE)
        end
        return f
    end
    f = CreateFrame("Frame", nil, parent, BACKDROP_TEMPLATE)
    UI.Backdrop(f, INSET_SHADE, { 0.45, 0.45, 0.45, 0.8 })
    return f
end

-- A tab under a window. frame.Tabs is filled, and the tabs of a named frame
-- are named <frame>TabN, as the game's PanelTemplates functions expect.
-- Placed by the caller.
function UI.WindowTab(frame, index, text, onClick)
    local name = frame:GetName() and (frame:GetName() .. "Tab" .. index) or nil
    local tab = UI.FromTemplate("Button", name, frame, "PanelTabButtonTemplate")
    if tab then
        tab.native = true
        tab:SetText(text)
        if not TryGame("PanelTemplates_TabResize", tab, 0) then
            tab:SetWidth(math.max(60, math.ceil(tab:GetTextWidth() or 0) + 30))
        end
    else
        tab = UI.TabButton(frame, text)
        tab:SetHeight(24)
    end
    tab:SetID(index)
    tab:SetScript("OnClick", onClick)
    frame.Tabs = frame.Tabs or {}
    frame.Tabs[index] = tab
    return tab
end

function UI.SelectWindowTab(frame, index)
    local tabs = frame.Tabs or {}
    if tabs[1] and tabs[1].native and TryGame("PanelTemplates_SetNumTabs", frame, #tabs)
        and TryGame("PanelTemplates_SetTab", frame, index) then
        return
    end
    for i, tab in ipairs(tabs) do
        if tab.SetSelected then
            tab:SetSelected(i == index)
        else
            tab:SetEnabled(i ~= index)
        end
    end
end

-- A dropdown of the game: one choice among options ({ { value, text } } or a
-- function giving them); get() gives the value, set(value) changes it. When
-- the game's dropdown is missing: a button that goes through the choices,
-- showing cycleFormat ("Period: %s"). d:Refresh() shows the current choice.
function UI.Dropdown(parent, width, options, get, set, cycleFormat, tip)
    local function List()
        if type(options) == "function" then
            return options()
        end
        return options
    end
    local d = UI.FromTemplate("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    if d and type(d.SetupMenu) == "function" then
        d.native = true
        d:SetWidth(width)
        local function Generator(_, root)
            for _, option in ipairs(List()) do
                local value = option.value
                root:CreateRadio(option.text, function()
                    return get() == value
                end, function()
                    set(value)
                end, value)
            end
        end
        if pcall(d.SetupMenu, d, Generator) then
            function d:Refresh()
                if not (self.IsMenuOpen and self:IsMenuOpen()) then
                    pcall(self.GenerateMenu, self)
                end
            end
            if tip then
                UI.SetTip(d, { tip[1], tip[2] })
            end
            return d
        end
        UI.templates.WowStyle1DropdownTemplate = false
        d:Hide()
    end
    return UI.Cycle(parent, cycleFormat, options, get, set, tip and tip[2])
end

-- A menu at the mouse, for a right click. items: { text, func, checked,
-- radio (a choice among several), title }. The game's menu when it has
-- one, else the add-on's own.
function UI.ContextMenu(owner, items)
    if type(MenuUtil) == "table" and type(MenuUtil.CreateContextMenu) == "function" then
        local ok = pcall(MenuUtil.CreateContextMenu, owner, function(_, root)
            for _, item in ipairs(items) do
                local func = item.func or function() end
                if item.title then
                    root:CreateTitle(item.text)
                elseif item.radio then
                    root:CreateRadio(item.text, function()
                        return item.checked and true or false
                    end, func)
                else
                    root:CreateButton(item.text, func)
                end
            end
        end)
        if ok then
            UI.templates.MenuUtil = true
            return
        end
    end
    UI.templates.MenuUtil = false
    local list = {}
    for _, item in ipairs(items) do
        if not item.title then
            list[#list + 1] = item
        end
    end
    return UI.Menu(owner, list)
end

-- A bar with a text in the middle, in the game's style:
-- bar:SetProgress(fraction, color, text).
function UI.ProgressBar(parent, width, height)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetSize(width, height)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints(bar)
    UI.SetColor(bar.bg, { 0, 0, 0 }, 0.6)
    -- The border and the text are above the bar.
    bar.border = CreateFrame("Frame", nil, bar, BACKDROP_TEMPLATE)
    bar.border:SetPoint("TOPLEFT", bar, "TOPLEFT", -3, 3)
    bar.border:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 3, -3)
    if bar.border.SetBackdrop then
        bar.border:SetBackdrop({
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        bar.border:SetBackdropBorderColor(0.55, 0.55, 0.55, 0.9)
    end
    bar.text = UI.Text(bar.border, "GameFontHighlightSmall", C.WHITE, "CENTER")
    bar.text:SetPoint("CENTER", bar, "CENTER", 0, 0)
    function bar:SetProgress(fraction, color, text)
        fraction = ns.Clamp(tonumber(fraction) or 0, 0, 1)
        self.value = fraction
        self:SetValue(fraction)
        color = color or C.GOLD
        self:SetStatusBarColor(color[1], color[2], color[3])
        self.text:SetText(text or "")
    end
    bar:SetProgress(0)
    return bar
end

---------------------------------------------------------------------------
-- Menu and confirmation
---------------------------------------------------------------------------
local menu

-- A small menu under a button. items: { text, func, checked }.
function UI.Menu(owner, items)
    if not menu then
        menu = CreateFrame("Frame", "BattleLedgerForeverMenu", UIParent, BACKDROP_TEMPLATE)
        UI.Backdrop(menu, 0.95)
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        menu:Hide()
        menu.buttons = {}
        UI.CloseWithEscape("BattleLedgerForeverMenu")
    end
    if menu:IsShown() and menu.owner == owner then
        menu:Hide()
        return
    end
    menu.owner = owner
    local width = 100
    for i, item in ipairs(items) do
        local b = menu.buttons[i]
        if not b then
            b = CreateFrame("Button", nil, menu)
            b:SetHeight(18)
            local highlight = b:CreateTexture(nil, "HIGHLIGHT")
            highlight:SetAllPoints(b)
            UI.SetColor(highlight, C.WHITE, 0.12)
            b.text = UI.Text(b, "GameFontHighlightSmall")
            b.text:SetPoint("LEFT", b, "LEFT", 6, 0)
            b:SetScript("OnClick", function(self)
                menu:Hide()
                if self.item and self.item.func then
                    self.item.func()
                end
            end)
            menu.buttons[i] = b
        end
        b.item = item
        UI.Set(b.text, item.text, item.checked and C.GOLD or C.WHITE)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", menu, "TOPLEFT", 6, -6 - (i - 1) * 18)
        b:Show()
        width = math.max(width, math.ceil(b.text:GetStringWidth()) + 20)
    end
    for i = #items + 1, #menu.buttons do
        menu.buttons[i]:Hide()
    end
    for i = 1, #items do
        menu.buttons[i]:SetWidth(width)
    end
    menu:SetSize(width + 12, #items * 18 + 12)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
    menu:Show()
    return menu
end

function UI.CloseMenu()
    if menu then
        menu:Hide()
    end
end

local confirm

-- A question with two buttons, in place of the game's dialogs.
function UI.Confirm(text, acceptText, onAccept)
    if not confirm then
        confirm = UI.Panel("BattleLedgerForeverConfirm", UIParent, 360, 110)
        confirm:SetFrameStrata("FULLSCREEN_DIALOG")
        confirm:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
        confirm:EnableMouse(true)
        confirm:SetClampedToScreen(true)
        confirm:Hide()
        confirm.text = UI.Text(confirm, "GameFontHighlight", nil, "CENTER")
        confirm.text:SetPoint("TOPLEFT", confirm, "TOPLEFT", 16, -16)
        confirm.text:SetPoint("TOPRIGHT", confirm, "TOPRIGHT", -16, -16)
        confirm.accept = UI.Button(confirm, "", function()
            local fn = confirm.onAccept
            confirm:Hide()
            if fn then
                fn()
            end
        end, 120)
        confirm.cancel = UI.Button(confirm, L.BTN_CANCEL, function()
            confirm:Hide()
        end, 120)
        confirm.accept:SetPoint("BOTTOMRIGHT", confirm, "BOTTOM", -6, 14)
        confirm.cancel:SetPoint("BOTTOMLEFT", confirm, "BOTTOM", 6, 14)
        UI.CloseWithEscape("BattleLedgerForeverConfirm")
    end
    confirm.text:SetText(text)
    confirm.accept:SetText(acceptText)
    confirm.onAccept = onAccept
    confirm:SetHeight(math.max(100, math.ceil(confirm.text:GetStringHeight()) + 66))
    confirm:Show()
    return confirm
end

---------------------------------------------------------------------------
-- Tables and lists
---------------------------------------------------------------------------
-- The cells of a row, from columns { key, width, justify }: row.cells[key].
function UI.Cells(row, columns, font, x)
    row.cells = row.cells or {}
    x = x or 4
    for _, column in ipairs(columns) do
        local fs = UI.Cell(row, column.width, column.justify or "LEFT", font)
        fs:SetPoint("LEFT", row, "LEFT", x, 0)
        row.cells[column.key] = fs
        x = x + column.width + (column.gap or 4)
    end
    return x
end

-- A header row: one button per column, with its tooltip and an optional
-- click (to sort). Returns the row; row.buttons[key].
function UI.Header(parent, columns, labels, tips, onClick)
    local header = CreateFrame("Frame", nil, parent)
    header:SetHeight(16)
    header.buttons = {}
    local x = 4
    for _, column in ipairs(columns) do
        local b = CreateFrame("Button", nil, header)
        b:SetSize(column.width, 16)
        b:SetPoint("LEFT", header, "LEFT", x, 0)
        b.text = UI.Cell(b, column.width, column.justify or "LEFT", "GameFontNormalSmall")
        b.text:SetPoint("LEFT", b, "LEFT", 0, 0)
        b.text:SetText(labels[column.key] or "")
        b.key = column.key
        if onClick then
            local highlight = b:CreateTexture(nil, "HIGHLIGHT")
            highlight:SetAllPoints(b)
            UI.SetColor(highlight, C.WHITE, 0.08)
            b:SetScript("OnClick", function(self)
                onClick(self.key)
            end)
        end
        local tip = tips and tips[column.key]
        if tip then
            UI.SetTip(b, { labels[column.key] or "", tip })
        end
        header.buttons[column.key] = b
        x = x + column.width + (column.gap or 4)
    end
    header:SetWidth(x)
    return header
end

local function ScrollButton(parent, direction, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(16, 16)
    local path = "Interface\\Buttons\\UI-ScrollBar-Scroll" .. direction .. "Button-"
    b:SetNormalTexture(path .. "Up")
    b:SetPushedTexture(path .. "Down")
    b:SetDisabledTexture(path .. "Disabled")
    b:SetHighlightTexture(path .. "Highlight", "ADD")
    for _, texture in ipairs({ b:GetNormalTexture(), b:GetPushedTexture(), b:GetDisabledTexture(),
        b:GetHighlightTexture() }) do
        texture:SetTexCoord(0.2, 0.8, 0.25, 0.75)
    end
    b:SetScript("OnClick", onClick)
    return b
end

-- A list that shows a window of a long list: a fixed number of rows are
-- created once and filled again when scrolling, so 5,000 matches scroll as
-- fast as 10. opts: rows, rowHeight, width, create(row), fill(row, item),
-- onClick(row, item, button), tip(row, item).
function UI.List(parent, opts)
    local rowHeight, count = opts.rowHeight or 16, opts.rows or 10
    local list = CreateFrame("Frame", nil, parent)
    list:SetSize(opts.width, rowHeight * count)
    list.items, list.offset, list.rows = {}, 0, {}
    local rowWidth = opts.width - 20

    local function Scroll(delta)
        list:SetOffset(list.offset + delta)
    end

    for i = 1, count do
        local row = CreateFrame("Button", nil, list)
        row:SetSize(rowWidth, rowHeight)
        row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -(i - 1) * rowHeight)
        if i % 2 == 1 then
            local stripe = row:CreateTexture(nil, "BACKGROUND")
            stripe:SetAllPoints(row)
            UI.SetColor(stripe, C.WHITE, 0.04)
        end
        local highlight = row:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetAllPoints(row)
        UI.SetColor(highlight, C.WHITE, 0.1)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row:EnableMouseWheel(true)
        row:SetScript("OnMouseWheel", function(_, delta)
            Scroll(-delta * 3)
        end)
        row:SetScript("OnClick", function(self, button)
            if self.item and opts.onClick then
                opts.onClick(self, self.item, button)
            end
        end)
        row:SetScript("OnEnter", function(self)
            if self.item and opts.tip then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                opts.tip(self, self.item)
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", UI.HideTip)
        if opts.create then
            opts.create(row, i)
        end
        list.rows[i] = row
    end

    local bar = CreateFrame("Slider", nil, list)
    bar:SetPoint("TOPRIGHT", list, "TOPRIGHT", 0, -16)
    bar:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", 0, 16)
    bar:SetWidth(16)
    bar:SetOrientation("VERTICAL")
    bar:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
    local thumb = bar:GetThumbTexture()
    if thumb then
        thumb:SetSize(16, 24)
    end
    local track = bar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints(bar)
    UI.SetColor(track, C.WHITE, 0.05)
    bar:SetMinMaxValues(0, 0)
    bar:SetValueStep(1)
    if bar.SetObeyStepOnDrag then
        bar:SetObeyStepOnDrag(true)
    end
    bar:SetValue(0)
    bar:SetScript("OnValueChanged", function(_, value)
        value = math.floor(value + 0.5)
        if value ~= list.offset then
            list.offset = value
            list:Update()
        end
    end)
    list.bar = bar
    list.up = ScrollButton(list, "Up", function()
        Scroll(-1)
    end)
    list.up:SetPoint("BOTTOM", bar, "TOP", 0, 0)
    list.down = ScrollButton(list, "Down", function()
        Scroll(1)
    end)
    list.down:SetPoint("TOP", bar, "BOTTOM", 0, 0)

    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta)
        Scroll(-delta * 3)
    end)

    function list:MaxOffset()
        return math.max(#self.items - count, 0)
    end

    function list:SetOffset(offset)
        offset = ns.Clamp(math.floor(offset or 0), 0, self:MaxOffset())
        if offset == self.offset then
            return
        end
        self.offset = offset
        bar:SetValue(offset)
        self:Update()
    end

    -- keepOffset: a refresh keeps the place in the list.
    function list:SetItems(items, keepOffset)
        self.items = items or {}
        local maxOffset = self:MaxOffset()
        local scrollable = maxOffset > 0
        bar:SetMinMaxValues(0, maxOffset)
        bar:SetShown(scrollable)
        self.up:SetShown(scrollable)
        self.down:SetShown(scrollable)
        self.offset = keepOffset and ns.Clamp(self.offset, 0, maxOffset) or 0
        bar:SetValue(self.offset)
        self:Update()
    end

    function list:Update()
        for i, row in ipairs(self.rows) do
            local index = self.offset + i
            local item = self.items[index]
            row.item, row.index = item, index
            if item then
                opts.fill(row, item, index)
                row:Show()
            else
                row:Hide()
            end
        end
        self.up:SetEnabled(self.offset > 0)
        self.down:SetEnabled(self.offset < self:MaxOffset())
    end

    return list
end

---------------------------------------------------------------------------
-- Text boxes and the text window
---------------------------------------------------------------------------
-- An edit box in a scroll frame (named: older scroll templates need a name).
-- readOnlyText: a function giving the text put back when the player types.
function UI.ScrollEdit(parent, name, width, readOnlyText)
    local scroll = CreateFrame("ScrollFrame", name, parent, "UIPanelScrollFrameTemplate")
    local edit = CreateFrame("EditBox", name and (name .. "Edit") or nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
    edit:SetWidth(width)
    pcall(edit.SetMaxLetters, edit, 0)
    pcall(edit.SetMaxBytes, edit, 0)
    edit:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    if readOnlyText then
        edit:SetScript("OnEditFocusGained", function(self)
            self:HighlightText()
        end)
        edit:SetScript("OnTextChanged", function(self, userInput)
            if userInput then
                self:SetText(readOnlyText() or "")
                self:HighlightText()
            end
        end)
    end
    scroll:SetScrollChild(edit)
    return scroll, edit
end

-- A window with a text to copy, all selected (Ctrl+C), like /rpf export.
-- opts: name, title, hint, readOnly, check = { label, tip }, width, height.
function UI.TextWindow(opts)
    local width, height = opts.width or 640, opts.height or 420
    local f = UI.Window(opts.name, UIParent, width, height, opts.title or ns.TITLE)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    UI.Movable(f)
    f:Hide()
    f.text = ""

    f.hint = UI.Text(f, "GameFontHighlightSmall")
    f.hint:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -32)
    f.hint:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    f.hint:SetText(opts.hint or "")
    local inset = UI.Inset(f)
    inset:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -50)
    inset:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 38)

    f.scroll, f.edit = UI.ScrollEdit(inset, opts.name .. "Scroll", width - 64, opts.readOnly and function()
        return f.text
    end)
    f.scroll:SetPoint("TOPLEFT", inset, "TOPLEFT", 8, -6)
    f.scroll:SetPoint("BOTTOMRIGHT", inset, "BOTTOMRIGHT", -28, 6)
    f.edit:SetScript("OnEscapePressed", function()
        f:Hide()
    end)

    f.selectAll = UI.Button(f, L.SELECT_ALL, function()
        f:SelectAll()
    end)
    f.selectAll:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 10)
    f.count = UI.Text(f, "GameFontHighlightSmall")
    f.count:SetPoint("LEFT", f.selectAll, "RIGHT", 10, 0)
    if opts.check then
        f.check = UI.Check(f, opts.check.label, nil, opts.check.tip)
        f.check:SetPoint("BOTTOMLEFT", f, "BOTTOM", 40, 9)
    end

    function f:SetText(text)
        self.text = text or ""
        self.edit:SetText(self.text)
    end
    function f:SelectAll()
        self.edit:SetFocus()
        self.edit:HighlightText()
    end
    UI.CloseWithEscape(opts.name)
    return f
end

---------------------------------------------------------------------------
-- Positions
---------------------------------------------------------------------------
UI.positioned = {} -- key -> frame, for "Reset positions"
UI.resetCallbacks = {}

-- Drag to move. key: where the position is saved (nil: not saved).
-- canMove: a function that says whether the frame may move now.
function UI.Movable(frame, key, canMove)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self)
        if canMove and not canMove(self) then
            return
        end
        self.blfMoving = true
        UI.HideTip()
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self)
        if not self.blfMoving then
            return
        end
        self.blfMoving = false
        self:StopMovingOrSizing()
        if self.SetUserPlaced then
            self:SetUserPlaced(false)
        end
        if key then
            UI.SavePosition(self, key)
        end
    end)
end

-- The top-left corner is saved relative to the screen's, so that a frame
-- that grows does so downwards.
function UI.SavePosition(frame, key)
    local left, top = frame:GetLeft(), frame:GetTop()
    local parentLeft, parentTop = UIParent:GetLeft(), UIParent:GetTop()
    if left and top and parentLeft and parentTop and ns.db then
        ns.db.positions[key] = {
            point = "TOPLEFT", x = math.floor(left - parentLeft + 0.5), y = math.floor(top - parentTop + 0.5),
        }
    end
    UI.PlaceSaved(frame, key)
end

-- Puts a frame at its saved place, else at its default place. default:
-- { point, relativePoint, x, y }, relative to the screen.
function UI.PlaceSaved(frame, key, default)
    if default then
        frame.blfDefaultPosition = default
    end
    local pos = ns.db and ns.db.positions[key]
    frame:ClearAllPoints()
    if type(pos) == "table" and tonumber(pos.x) and tonumber(pos.y) then
        frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", pos.x, pos.y)
    else
        local d = frame.blfDefaultPosition or { "CENTER", "CENTER", 0, 0 }
        frame:SetPoint(d[1], UIParent, d[2], d[3], d[4])
    end
end

-- The same, and the frame goes back there with "Reset positions".
function UI.ApplyPosition(frame, key, default)
    UI.positioned[key] = frame
    UI.PlaceSaved(frame, key, default)
end

-- /blf reset and the options: every window and button back in its place.
function UI.ResetPositions()
    local db = ns.db
    if not db then
        return
    end
    for key in pairs(db.positions) do
        db.positions[key] = nil
    end
    for key, frame in pairs(UI.positioned) do
        UI.ApplyPosition(frame, key)
    end
    for _, fn in ipairs(UI.resetCallbacks) do
        fn()
    end
    ns.Log("ui", "positions reset")
end

function UI.OnReset(fn)
    table.insert(UI.resetCallbacks, fn)
end
