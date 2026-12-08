-- Battle Ledger Forever: the on-screen counter (the counter of Honorable
-- Kills Forever, with more lines).
--
-- Off by default. Lines chosen in the options; it can be locked (it then
-- lets the clicks through) and moved; it grows downwards. The time in queue
-- is updated every second, the rest when something changes.

local _, ns = ...
local L = ns.L
local UI = ns.UI
local C = ns.COLORS

local PADDING = 8
local ROW = 15
local GAP = 16
local DEFAULT_POSITION = { "CENTER", "CENTER", 0, 160 }
local ORDER = { "hkTotal", "hkToday", "hkYesterday", "hkAccount", "rankLeft", "capLeft", "session", "queue" }

local counter

local function Settings()
    return ns.db.settings.counter
end

-- The lines to show now: { label, value, color }. A line with nothing to
-- say (no queue, maximum rank) is left out.
local function Lines()
    local rows = Settings().rows
    local kills = ns.Kills.Collect()
    local s = ns.Rank.GetState()
    local lines = {}
    local function add(label, value, color)
        lines[#lines + 1] = { label = label, value = value, color = color or C.WHITE }
    end
    for _, key in ipairs(ORDER) do
        if rows[key] then
            if key == "hkTotal" then
                add(L.COUNTER_HK_TOTAL, ns.FormatNumber(kills.lifetime))
            elseif key == "hkToday" then
                add(L.COUNTER_HK_TODAY, ns.FormatNumber(kills.today))
            elseif key == "hkYesterday" then
                add(L.COUNTER_HK_YESTERDAY, ns.FormatNumber(kills.yesterday))
            elseif key == "hkAccount" then
                add(L.COUNTER_HK_ACCOUNT, ns.FormatNumber(kills.account))
            elseif key == "rankLeft" and s and s.rank then
                if s.isMax then
                    add(L.COUNTER_RANK_MAX, tostring(s.rank), C.GOLD)
                elseif s.remaining then
                    add(L.COUNTER_RANK_LEFT:format(s.rank + 1), ns.FormatNumber(s.remaining))
                end
            elseif key == "capLeft" and s and not s.isMax and s.weekLeft then
                if s.capped then
                    add(L.COUNTER_CAP_LEFT, L.CHAR_CAP_REACHED, C.GREEN)
                else
                    add(L.COUNTER_CAP_LEFT, ns.FormatNumber(s.weekLeft))
                end
            elseif key == "session" then
                local session = ns.Stats.Session()
                add(L.COUNTER_SESSION, L.COUNTER_SESSION_VALUE:format(session.matches, session.wins, session.losses,
                    ns.FormatNumber(session.points), ns.FormatNumber(session.honor)))
            elseif key == "queue" then
                for _, q in ipairs(ns.Queue.Current()) do
                    if q.status == "queued" and q.since then
                        local line = { label = L.COUNTER_QUEUE, color = C.WHITE, since = q.since }
                        line.value = ns.FormatClock(math.max(time() - q.since, 0))
                        lines[#lines + 1] = line
                    elseif q.status == "confirm" then
                        add(L.COUNTER_QUEUE, L.TAG_TITLE, C.GREEN)
                    end
                end
            end
        end
    end
    return lines
end

local function Text(index, side)
    local pool = counter[side]
    local fs = pool[index]
    if not fs then
        fs = UI.Text(counter, "GameFontHighlightSmall", nil, side == "labels" and "LEFT" or "RIGHT")
        pool[index] = fs
    end
    return fs
end

local function Layout(lines)
    local labelWidth, valueWidth = 0, 0
    for i, line in ipairs(lines) do
        local label, value = Text(i, "labels"), Text(i, "values")
        UI.Set(label, line.label, C.GOLD)
        UI.Set(value, line.value, line.color)
        labelWidth = math.max(labelWidth, math.ceil(label:GetStringWidth()))
        valueWidth = math.max(valueWidth, math.ceil(value:GetStringWidth()))
    end
    local width = PADDING * 2 + labelWidth + GAP + valueWidth
    for i = 1, #lines do
        local label, value = counter.labels[i], counter.values[i]
        local y = -PADDING - (i - 1) * ROW
        label:ClearAllPoints()
        label:SetPoint("TOPLEFT", counter, "TOPLEFT", PADDING, y)
        value:ClearAllPoints()
        value:SetPoint("TOPRIGHT", counter, "TOPRIGHT", -PADDING, y)
        label:Show()
        value:Show()
    end
    for i = #lines + 1, #counter.labels do
        counter.labels[i]:Hide()
        counter.values[i]:Hide()
    end
    counter:SetSize(math.max(width, 90), PADDING * 2 + math.max(#lines, 1) * ROW - 2)
    counter.lines = lines
end

local function ApplyLock()
    local locked = Settings().locked and true or false
    -- Locked: the clicks go through to the game.
    counter:EnableMouse(not locked)
end

local function Create()
    counter = CreateFrame("Frame", "BattleLedgerForeverCounter", UIParent, UI.BACKDROP_TEMPLATE)
    UI.Backdrop(counter, 0.6, { 0.6, 0.6, 0.6, 0.6 })
    counter:SetFrameStrata("MEDIUM")
    counter:SetClampedToScreen(true)
    counter:SetSize(120, 40)
    counter.labels, counter.values = {}, {}
    UI.Movable(counter, "counter", function()
        return not Settings().locked
    end)
    UI.ApplyPosition(counter, "counter", DEFAULT_POSITION)
    UI.SetTip(counter, function()
        UI.TipTitle(ns.TITLE)
        UI.TipLine(Settings().locked and L.COUNTER_LOCKED_TIP or L.COUNTER_MOVE_TIP)
    end)
    -- The time in queue goes on every second.
    counter:SetScript("OnUpdate", function(self, elapsed)
        self.blfTick = (self.blfTick or 0) + elapsed
        if self.blfTick < 1 then
            return
        end
        self.blfTick = 0
        for i, line in ipairs(self.lines or {}) do
            if line.since then
                line.value = ns.FormatClock(math.max(time() - line.since, 0))
                self.values[i]:SetText(line.value)
            end
        end
    end)
    counter:Hide()
    return counter
end

-- Shows, hides and fills the counter, from the settings.
function UI.UpdateCounter()
    if not ns.db then
        return
    end
    local settings = Settings()
    if not settings.shown then
        if counter then
            counter:Hide()
        end
        return
    end
    if not counter then
        Create()
    end
    ApplyLock()
    Layout(Lines())
    counter:Show()
end

function UI.ResetCounterPosition()
    if not ns.db then
        return
    end
    ns.db.positions.counter = nil
    if counter then
        UI.ApplyPosition(counter, "counter", DEFAULT_POSITION)
    end
end

function UI.Counter()
    return counter
end

local function RequestUpdate()
    if ns.db and Settings().shown then
        ns.Debounce("counter", 0.3, UI.UpdateCounter)
    end
end

ns.Listen("LOGIN", UI.UpdateCounter)
for _, message in ipairs({
    "RANK_CHANGED", "KILLS_CHANGED", "MATCH_RECORDED", "MATCHES_CHANGED", "QUEUE_CHANGED", "QUEUE_POP",
    "QUEUE_ENDED", "QUEUE_ENTERED", "CHARACTER_READY", "IMPORT_DONE",
}) do
    ns.Listen(message, RequestUpdate)
end
