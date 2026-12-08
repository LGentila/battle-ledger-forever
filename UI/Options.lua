-- Battle Ledger Forever: the options, in the game's AddOns menu.
--
-- One page, in a scroll frame, with five sections: window and buttons,
-- counter, alerts, data, characters. Every option has a tooltip. The
-- settings are for the whole account. The page is built the first time it
-- is shown. In combat, it opens after the combat.

local _, ns = ...
local L = ns.L
local UI = ns.UI
local C = ns.COLORS

local WIDTH = 600
local LEFT = 16
local INDENT = 20
local COLUMN = 300

local panel = CreateFrame("Frame", "BattleLedgerForeverOptions", UIParent)
panel.name = ns.TITLE
panel:Hide()
UI.optionsPanel = panel

local category
local built = false
local checks, refreshers = {}, {}

-- Not "Settings": that is the game's options API.
local function Saved()
    return ns.db.settings
end

---------------------------------------------------------------------------
-- Building blocks
---------------------------------------------------------------------------
local content
local y = 0

local function Space(height)
    y = y - height
end

local function Title(text)
    local fs = UI.Text(content, "GameFontNormalLarge")
    fs:SetPoint("TOPLEFT", content, "TOPLEFT", LEFT, y)
    fs:SetText(text)
    Space(24)
    return fs
end

local function Section(text)
    Space(8)
    local fs = UI.Text(content, "GameFontNormal")
    fs:SetPoint("TOPLEFT", content, "TOPLEFT", LEFT, y)
    fs:SetText(text)
    local line = content:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", content, "TOPLEFT", LEFT, y - 16)
    line:SetPoint("TOPRIGHT", content, "TOPLEFT", WIDTH - 10, y - 16)
    UI.SetColor(line, C.GOLD, 0.3)
    Space(24)
    return fs
end

-- A text that can change: fn gives it at each refresh.
local function Note(fn, lines, x)
    local fs = UI.Text(content, "GameFontHighlightSmall", C.SOFT)
    fs:SetPoint("TOPLEFT", content, "TOPLEFT", x or (LEFT + 4), y)
    fs:SetWidth(WIDTH - (x or (LEFT + 4)) - 20)
    if type(fn) == "function" then
        refreshers[#refreshers + 1] = function()
            fs:SetText(fn() or "")
        end
    else
        fs:SetText(fn or "")
    end
    Space(14 * (lines or 1) + 4)
    return fs
end

-- A box: get() gives its state, set(checked) changes the setting, enabled()
-- (optional) says whether it can be changed.
local function Check(text, tip, get, set, x, keepY, enabled)
    local check = UI.Check(content, text, function(checked)
        set(checked)
        UI.RefreshOptions()
    end, tip)
    check:SetPoint("TOPLEFT", content, "TOPLEFT", x or LEFT, y)
    check.get, check.enabled = get, enabled
    checks[#checks + 1] = check
    if not keepY then
        Space(26)
    end
    return check
end

local function Buttons(list)
    local previous
    for _, b in ipairs(list) do
        if previous then
            b:SetPoint("LEFT", previous, "RIGHT", 8, 0)
        else
            b:SetPoint("TOPLEFT", content, "TOPLEFT", LEFT + 4, y)
        end
        previous = b
    end
    Space(30)
end

local function Button(text, tip, onClick)
    local b = UI.Button(content, text, onClick)
    UI.SetTip(b, { text, tip })
    return b
end

local function ConfirmButton(text, tip, onConfirm)
    local b = UI.ConfirmButton(content, text, onConfirm)
    UI.SetTip(b, { text, tip })
    return b
end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------
local COUNTER_ROWS = {
    { key = "hkTotal", label = "OPT_ROW_HKTOTAL" }, { key = "rankLeft", label = "OPT_ROW_RANKLEFT" },
    { key = "hkToday", label = "OPT_ROW_HKTODAY" }, { key = "capLeft", label = "OPT_ROW_CAPLEFT" },
    { key = "hkYesterday", label = "OPT_ROW_HKYESTERDAY" }, { key = "session", label = "OPT_ROW_SESSION" },
    { key = "hkAccount", label = "OPT_ROW_HKACCOUNT" }, { key = "queue", label = "OPT_ROW_QUEUE" },
}

local function Build()
    built = true
    local scroll = CreateFrame("ScrollFrame", "BattleLedgerForeverOptionsScroll", panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -4)
    scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -28, 4)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(WIDTH, 100)
    scroll:SetScrollChild(content)
    panel.scroll, panel.content = scroll, content
    y = -10

    Title(ns.TITLE .. " " .. ns.AddonVersion())
    Note(L.OPT_INTRO)

    -- Window and buttons
    Section(L.OPT_SECTION_WINDOW)
    panel.minimap = Check(L.OPT_MINIMAP, L.OPT_MINIMAP_TIP, function()
        return Saved().minimap.shown
    end, function(checked)
        Saved().minimap.shown = checked
        UI.UpdateMinimapButton()
    end)
    panel.pvpButton = Check(L.OPT_PVP_BUTTON, L.OPT_PVP_BUTTON_TIP, function()
        return Saved().pvpButton.shown
    end, function(checked)
        Saved().pvpButton.shown = checked
        UI.UpdatePvPButton()
    end)
    panel.resetPositions = Button(L.OPT_RESET_POSITIONS, L.OPT_RESET_POSITIONS_TIP, function()
        UI.ResetPositions()
        ns.Print(L.RESET_DONE)
    end)
    Buttons({ panel.resetPositions })

    -- Counter
    Section(L.OPT_SECTION_COUNTER)
    local function counterShown()
        return Saved().counter.shown and true or false
    end
    panel.counter = Check(L.OPT_COUNTER, L.OPT_COUNTER_TIP, counterShown, function(checked)
        Saved().counter.shown = checked
        UI.UpdateCounter()
    end)
    panel.counterLock = Check(L.OPT_COUNTER_LOCK, L.OPT_COUNTER_LOCK_TIP, function()
        return Saved().counter.locked
    end, function(checked)
        Saved().counter.locked = checked
        UI.UpdateCounter()
    end, LEFT + INDENT, nil, counterShown)
    panel.counterRows = {}
    for i, row in ipairs(COUNTER_ROWS) do
        local left = i % 2 == 1
        local key = row.key
        local check = Check(L[row.label], L.OPT_ROW_TIP, function()
            return Saved().counter.rows[key]
        end, function(checked)
            Saved().counter.rows[key] = checked
            UI.UpdateCounter()
        end, left and (LEFT + INDENT) or COLUMN, left, counterShown)
        panel.counterRows[key] = check
    end
    panel.counterReset = Button(L.OPT_COUNTER_RESET, L.OPT_COUNTER_RESET_TIP, function()
        UI.ResetCounterPosition()
    end)
    Buttons({ panel.counterReset })
    refreshers[#refreshers + 1] = function()
        panel.counterReset:SetEnabled(counterShown())
    end

    -- Alerts
    Section(L.OPT_SECTION_ALERTS)
    local function alerts()
        return Saved().alerts
    end
    panel.tagSound = Check(L.OPT_TAG_SOUND, L.OPT_TAG_SOUND_TIP, function()
        return alerts().tagSound
    end, function(checked)
        alerts().tagSound = checked
    end)
    local sounds = {}
    for i = 1, UI.SOUND_COUNT do
        sounds[i] = { value = i, text = UI.SoundName(i) }
    end
    panel.soundChoice = UI.Cycle(content, L.OPT_TAG_CHOICE, sounds, function()
        return tonumber(alerts().tagSoundChoice) or 1
    end, function(value)
        alerts().tagSoundChoice = value
        UI.PlayAlertSound(value)
    end, L.OPT_TAG_CHOICE_TIP)
    panel.soundTry = Button(L.OPT_TAG_TRY, L.OPT_TAG_TRY_TIP, function()
        UI.PlayAlertSound(alerts().tagSoundChoice)
    end)
    panel.soundChoice:SetPoint("TOPLEFT", content, "TOPLEFT", LEFT + INDENT + 4, y)
    panel.soundTry:SetPoint("LEFT", panel.soundChoice, "RIGHT", 8, 0)
    Space(28)
    panel.tagSecond = Check(L.OPT_TAG_SECOND, L.OPT_TAG_SECOND_TIP, function()
        return alerts().tagSecondSound
    end, function(checked)
        alerts().tagSecondSound = checked
    end)
    panel.tagFlash = Check(L.OPT_TAG_FLASH, L.OPT_TAG_FLASH_TIP, function()
        return alerts().tagFlash
    end, function(checked)
        alerts().tagFlash = checked
    end)
    panel.tagCountdown = Check(L.OPT_TAG_COUNTDOWN, L.OPT_TAG_COUNTDOWN_TIP, function()
        return alerts().tagCountdown
    end, function(checked)
        alerts().tagCountdown = checked
    end)
    panel.capAlert = Check(L.OPT_CAP_ALERT, L.OPT_CAP_ALERT_TIP, function()
        return alerts().cap
    end, function(checked)
        alerts().cap = checked
    end)
    panel.matchLine = Check(L.OPT_MATCH_LINE, L.OPT_MATCH_LINE_TIP, function()
        return alerts().matchLine
    end, function(checked)
        alerts().matchLine = checked
    end)

    -- Data
    Section(L.OPT_SECTION_DATA)
    panel.hkfStatus = Note(function()
        return ns.Import.StatusText("hkf")
    end, 2)
    panel.rpfStatus = Note(function()
        return ns.Import.StatusText("rpf")
    end, 2)
    panel.importAgain = Button(L.OPT_IMPORT_AGAIN, L.OPT_IMPORT_AGAIN_TIP, function()
        ns.Import.RunNow()
        UI.RefreshOptions()
    end)
    Buttons({ panel.importAgain })
    panel.useCommunity = Check(L.OPT_USE_COMMUNITY, L.OPT_USE_COMMUNITY_TIP, function()
        return Saved().data.useCommunity
    end, function(checked)
        Saved().data.useCommunity = checked
        ns.Stats.Invalidate()
        ns.Fire("COMMUNITY_CHANGED")
    end)
    panel.community = Note(function()
        return L.SHARE_COMMUNITY:format(ns.Share.ContributorCount())
    end, 1, LEFT + INDENT + 4)
    panel.clearCommunity = ConfirmButton(L.OPT_CLEAR_COMMUNITY, L.OPT_CLEAR_COMMUNITY_TIP, function()
        ns.Share.Clear()
        ns.Print(L.SHARE_CLEARED)
        UI.RefreshOptions()
    end)
    panel.share = Button(L.OPT_SHARE, L.OPT_SHARE_TIP, function()
        UI.ShowShare()
    end)
    Buttons({ panel.share, panel.clearCommunity })
    panel.forget = ConfirmButton(L.BTN_FORGET, L.OPT_FORGET_TIP, function()
        ns.Stats.Forget()
        ns.Print(L.FORGET_DONE)
    end)
    panel.export = Button(L.BTN_EXPORT, L.OPT_EXPORT_TIP, function()
        ns.Export.Show()
    end)
    Buttons({ panel.forget, panel.export })

    -- Characters
    Section(L.OPT_SECTION_CHARACTERS)
    panel.characters = Button(L.OPT_OPEN_CHARACTERS, L.OPT_OPEN_CHARACTERS_TIP, function()
        UI.ShowTab("characters")
        -- Above the game's options window.
        if UI.frame then
            UI.frame:SetFrameStrata("DIALOG")
            UI.frame:Raise()
        end
    end)
    Buttons({ panel.characters })

    content:SetHeight(math.ceil(-y + 20))
end

function UI.RefreshOptions()
    if not (built and ns.db and panel:IsShown()) then
        return
    end
    for _, check in ipairs(checks) do
        check:SetChecked(check.get() and true or false)
        if check.enabled then
            UI.SetCheckEnabled(check, check.enabled())
        end
    end
    panel.soundChoice:Refresh()
    for _, fn in ipairs(refreshers) do
        fn()
    end
end

panel:SetScript("OnShow", function()
    if not ns.db then
        return
    end
    if not built then
        Build()
    end
    UI.RefreshOptions()
end)

-- Called by the options windows that know them.
panel.refresh, panel.OnRefresh = UI.RefreshOptions, UI.RefreshOptions

for _, message in ipairs({ "IMPORT_DONE", "COMMUNITY_CHANGED" }) do
    ns.Listen(message, function()
        UI.RefreshOptions()
    end)
end

---------------------------------------------------------------------------
-- Registration and opening
---------------------------------------------------------------------------
local function Register()
    if category then
        return
    end
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        category = ns.SafeCall(Settings.RegisterCanvasLayoutCategory, panel, ns.TITLE)
        if category then
            ns.SafeCall(Settings.RegisterAddOnCategory, category)
        end
    elseif _G.InterfaceOptions_AddCategory then
        ns.SafeCall(_G.InterfaceOptions_AddCategory, panel)
        category = panel
    end
end
Register()

local openAfterCombat = false

function UI.OpenOptions()
    if not ns.db then
        return
    end
    if ns.InCombat() then
        if not openAfterCombat then
            ns.Print(L.COMBAT_LATER)
        end
        openAfterCombat = true
        return
    end
    openAfterCombat = false
    if category and category ~= panel and Settings and Settings.OpenToCategory then
        local id = category.GetID and category:GetID() or category.ID
        ns.SafeCall(Settings.OpenToCategory, id)
    elseif _G.InterfaceOptionsFrame_OpenToCategory then
        -- The old window may open on another page the first time.
        ns.SafeCall(_G.InterfaceOptionsFrame_OpenToCategory, panel)
        ns.SafeCall(_G.InterfaceOptionsFrame_OpenToCategory, panel)
    end
end

ns.Listen("COMBAT_ENDED", function()
    if openAfterCombat then
        UI.OpenOptions()
    end
end)
