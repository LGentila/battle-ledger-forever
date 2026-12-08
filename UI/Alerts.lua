-- Battle Ledger Forever: the queue pop alert and the weekly cap alert.
--
-- Queue pop: a loud sound on the "Master" channel, the game icon flashing in
-- the taskbar, and a countdown that can be moved and closes by itself (in
-- the battleground, at the expiration, or when the invitation is declined).
-- A second sound 10 seconds before the end. The add-on cannot click "Enter"
-- for the player. Weekly cap: a line in the chat and a text on the screen.

local _, ns = ...
local L = ns.L
local UI = ns.UI
local C = ns.COLORS

local SECOND_SOUND_AT = 10 -- seconds before the end of the invitation
local DEFAULT_POSITION = { "TOP", "TOP", 0, -170 }

-- Sounds to choose from, with their identifier if SOUNDKIT lacks the name.
local SOUNDS = {
    { kit = "PVP_THROUGH_QUEUE", id = 8459 },
    { kit = "READY_CHECK", id = 8960 },
    { kit = "RAID_WARNING", id = 8959 },
    { kit = "ALARM_CLOCK_WARNING_3", id = 12889 },
}
UI.SOUND_COUNT = #SOUNDS

local function Settings()
    return ns.db.settings.alerts
end

-- Plays a sound of the list on the Master channel: it is heard even with
-- the effects muted.
function UI.PlayAlertSound(choice)
    local sound = SOUNDS[tonumber(choice) or 1] or SOUNDS[1]
    local id = SOUNDKIT and SOUNDKIT[sound.kit] or sound.id
    if PlaySound then
        ns.SafeCall(PlaySound, id, "Master")
    end
end

function UI.SoundName(choice)
    choice = tonumber(choice) or 1
    if not SOUNDS[choice] then
        choice = 1
    end
    return L["SOUND_" .. choice]
end

---------------------------------------------------------------------------
-- Countdown
---------------------------------------------------------------------------
local alert

local function Close()
    if alert then
        alert.slot = nil
        alert:Hide()
    end
end

local function Create()
    alert = UI.Panel("BattleLedgerForeverTagAlert", UIParent, 300, 112)
    alert:SetFrameStrata("DIALOG")
    alert:SetClampedToScreen(true)
    UI.Movable(alert, "tag")
    UI.ApplyPosition(alert, "tag", DEFAULT_POSITION)
    alert.title = UI.Text(alert, "GameFontNormalLarge", C.GREEN, "CENTER")
    alert.title:SetPoint("TOP", alert, "TOP", 0, -12)
    alert.title:SetText(L.TAG_TITLE)
    alert.bg = UI.Text(alert, "GameFontHighlight", C.WHITE, "CENTER")
    alert.bg:SetPoint("TOP", alert.title, "BOTTOM", 0, -6)
    alert.time = UI.Text(alert, "GameFontNormalLarge", C.GOLD, "CENTER")
    pcall(alert.time.SetFont, alert.time, "Fonts\\FRIZQT__.TTF", 26, "OUTLINE")
    alert.time:SetPoint("TOP", alert.bg, "BOTTOM", 0, -6)
    alert.hint = UI.Text(alert, "GameFontDisableSmall", nil, "CENTER")
    alert.hint:SetPoint("BOTTOM", alert, "BOTTOM", 0, 10)
    alert.hint:SetText(L.TAG_HINT)
    local close = CreateFrame("Button", nil, alert, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", alert, "TOPRIGHT", -2, -2)
    close:SetScript("OnClick", Close)
    alert.close = close
    alert:Hide()

    alert:SetScript("OnUpdate", function(self, elapsed)
        self.blfTick = (self.blfTick or 0) + elapsed
        if self.blfTick < 0.2 then
            return
        end
        self.blfTick = 0
        UI.UpdateTagAlert()
    end)
    return alert
end

-- The countdown: seconds left, read in the game; else the time since the
-- invitation.
function UI.UpdateTagAlert()
    if not (alert and alert.slot) then
        return
    end
    local left = ns.Queue.SecondsLeft(alert.slot)
    if left then
        alert.time:SetText(L.TAG_LEFT:format(ns.FormatClock(left)))
        UI.TextColor(alert.time, left <= SECOND_SOUND_AT and C.RED or C.GOLD)
        if left <= SECOND_SOUND_AT and not alert.secondPlayed and alert.knewTime then
            alert.secondPlayed = true
            if Settings().tagSecondSound then
                UI.PlayAlertSound(Settings().tagSoundChoice)
            end
        end
        alert.knewTime = alert.knewTime or left > SECOND_SOUND_AT
        if left <= 0 then
            Close()
        end
    else
        local since = math.max(time() - (alert.popAt or time()), 0)
        alert.time:SetText(L.TAG_SINCE:format(ns.FormatShortTime(since)))
        UI.TextColor(alert.time, C.GOLD)
        -- Never left on the screen: an invitation lasts much less than this.
        if since > 180 then
            Close()
        end
    end
end

function UI.TagAlert()
    return alert
end

local function OnPop(slot, q)
    if not ns.db then
        return
    end
    local settings = Settings()
    if settings.tagSound then
        UI.PlayAlertSound(settings.tagSoundChoice)
    end
    if settings.tagFlash and FlashClientIcon then
        ns.SafeCall(FlashClientIcon)
    end
    if not settings.tagCountdown then
        return
    end
    if not alert then
        Create()
    end
    alert.slot = slot
    alert.popAt = (type(q) == "table" and q.popAt) or time()
    alert.secondPlayed = false
    alert.knewTime = false
    local name = type(q) == "table" and (q.name or (q.key and ns.BG.Name(q.key))) or nil
    alert.bg:SetText(L.TAG_BG:format(name or L.UNKNOWN))
    alert:Show()
    UI.UpdateTagAlert()
end

-- The invitation of the slot shown is over: entered, declined or expired.
local function OnPopEnded(slot)
    if alert and alert.slot and (slot == nil or slot == alert.slot) then
        Close()
    end
end

ns.Listen("QUEUE_POP", OnPop)
ns.Listen("QUEUE_ENTERED", OnPopEnded)
ns.Listen("QUEUE_POP_ENDED", OnPopEnded)
ns.Listen("ENTERING_WORLD", function()
    if ns.InBattleground() then
        OnPopEnded(nil)
    end
end)

---------------------------------------------------------------------------
-- Weekly cap
---------------------------------------------------------------------------
ns.Listen("CAP_REACHED", function()
    if not (ns.db and Settings().cap) then
        return
    end
    local text = L.CAP_ALERT:format(ns.FormatTime(ns.SecondsUntilWeeklyReset()))
    ns.Print(text)
    if UIErrorsFrame and UIErrorsFrame.AddMessage then
        ns.SafeCall(UIErrorsFrame.AddMessage, UIErrorsFrame, text, C.ORANGE[1], C.ORANGE[2], C.ORANGE[3])
    end
end)
