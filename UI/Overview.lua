-- Battle Ledger Forever: the Overview tab.
--
-- Compact blocks; clicking a block opens its tab. Every block shows
-- something from the first login: never a "?", estimates in grey.

local _, ns = ...
local L = ns.L
local UI = ns.UI
local C = ns.COLORS

local GAP = 8
local COLUMN = math.floor((UI.CONTENT_WIDTH - GAP) / 2)
local LINE = 14
local FormatNumber = ns.FormatNumber

-- A block: a title, then lines filled by Fill().
local function NewBlock(page, x, y, width, height, target)
    local block = CreateFrame("Button", nil, page, UI.BACKDROP_TEMPLATE)
    block:SetSize(width, height)
    block:SetPoint("TOPLEFT", page, "TOPLEFT", x, y)
    UI.Backdrop(block, 0.35, { 0.6, 0.6, 0.6, 0.6 })
    block.title = UI.Text(block, "GameFontNormal")
    block.title:SetPoint("TOPLEFT", block, "TOPLEFT", 8, -7)
    block.lines = {}
    block.textWidth = width - 16
    if target then
        local highlight = block:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetPoint("TOPLEFT", block, "TOPLEFT", 3, -3)
        highlight:SetPoint("BOTTOMRIGHT", block, "BOTTOMRIGHT", -3, 3)
        UI.SetColor(highlight, C.WHITE, 0.05)
        block:SetScript("OnClick", function()
            UI.PlayClick(true)
            UI.ShowTab(target)
        end)
        UI.SetTip(block, function(self)
            UI.TipTitle(self.title:GetText())
            if self.tipExtra then
                UI.TipLine(self.tipExtra)
            end
            UI.TipLine(L.CLICK_TO_OPEN:format(UI.TabLabel(target)), C.GREY)
        end)
    else
        block:EnableMouse(false)
    end
    return block
end

-- items: { text, color, font } or { bar = fraction, color = color }.
local function Fill(block, items)
    local y = -26
    local shown, barShown = 0, false
    for _, item in ipairs(items) do
        if item.bar then
            if not block.bar then
                block.bar = UI.Bar(block, block.textWidth, 8)
            end
            block.bar:ClearAllPoints()
            block.bar:SetPoint("TOPLEFT", block, "TOPLEFT", 8, y - 2)
            block.bar:SetValue(item.bar, item.color)
            block.bar:Show()
            barShown = true
            y = y - 14
        else
            shown = shown + 1
            local fs = block.lines[shown]
            if not fs then
                fs = UI.Text(block, "GameFontHighlightSmall")
                fs:SetWidth(block.textWidth)
                block.lines[shown] = fs
            end
            fs:SetFontObject(item[3] or GameFontHighlightSmall)
            UI.Set(fs, item[1], item[2] or C.WHITE)
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", block, "TOPLEFT", 8, y)
            fs:Show()
            y = y - math.max(LINE, math.ceil(fs:GetStringHeight() or LINE) + 2)
        end
    end
    for i = shown + 1, #block.lines do
        block.lines[i]:Hide()
    end
    if block.bar and not barShown then
        block.bar:Hide()
    end
end

-- A small table: a header row, then labelled rows of values.
local function NewTable(block, columns, rowCount)
    block.cells = {}
    local valueWidth = 70
    for r = 0, rowCount do
        local y = -24 - r * LINE
        local label = UI.Cell(block, block.textWidth - columns * valueWidth, "LEFT")
        label:SetPoint("TOPLEFT", block, "TOPLEFT", 8, y)
        block.cells[r] = { label = label }
        for c = 1, columns do
            local fs = UI.Cell(block, valueWidth, "RIGHT", r == 0 and "GameFontNormalSmall" or nil)
            fs:SetPoint("TOPRIGHT", block, "TOPLEFT", 8 + block.textWidth - (columns - c) * valueWidth, y)
            block.cells[r][c] = fs
        end
    end
end

local function Build(page)
    local left, right = 0, COLUMN + GAP
    page.rank = NewBlock(page, left, 0, COLUMN, 100, "ranks")
    page.rank.title:SetText(L.OV_RANK)
    page.cap = NewBlock(page, left, -108, COLUMN, 86, "ranks")
    page.cap.title:SetText(L.OV_CAP)
    page.best = NewBlock(page, left, -202, COLUMN, 72, "ranks")
    page.best.title:SetText(L.OV_BEST)
    page.cta = NewBlock(page, left, -282, COLUMN, 72, "ranks")
    page.cta.title:SetText(L.OV_CTA)

    page.queue = NewBlock(page, right, 0, COLUMN, 72, "battlegrounds")
    page.queue.title:SetText(L.OV_QUEUE)
    page.today = NewBlock(page, right, -80, COLUMN, 112, "history")
    page.today.title:SetText(L.OV_TODAY)
    page.today.tipExtra = L.OV_SESSION_TIP
    NewTable(page.today, 2, 5)
    page.kills = NewBlock(page, right, -200, COLUMN, 58, "kills")
    page.kills.title:SetText(L.OV_KILLS)
    page.kills.cells = {}
    local half = math.floor(page.kills.textWidth / 2)
    for i = 1, 4 do
        local x = 8 + ((i - 1) % 2) * (half + 8)
        local y = -24 - math.floor((i - 1) / 2) * LINE
        local label = UI.Cell(page.kills, half - 60, "LEFT")
        label:SetPoint("TOPLEFT", page.kills, "TOPLEFT", x, y)
        local value = UI.Cell(page.kills, 60, "RIGHT")
        value:SetPoint("TOPRIGHT", page.kills, "TOPLEFT", x + half - 8, y)
        page.kills.cells[i] = { label = label, value = value }
    end
    page.last = NewBlock(page, right, -266, COLUMN, 88, "history")
    page.last.title:SetText(L.OV_LAST)

    -- First launch: welcome and state of the import.
    page.welcome = NewBlock(page, left, -362, UI.CONTENT_WIDTH, 68)
    page.welcome.title:SetText(L.OV_WELCOME)
    page.welcome.textWidth = UI.CONTENT_WIDTH - 120
    page.welcome.ok = UI.Button(page.welcome, L.OV_WELCOME_OK, function()
        ns.db.settings.window.welcomeDismissed = true
        UI.Refresh()
    end)
    page.welcome.ok:SetPoint("BOTTOMRIGHT", page.welcome, "BOTTOMRIGHT", -10, 10)
end

local function RankItems(s)
    if not (s and s.rank) then
        return { { L.OV_NO_RANK, C.GREY } }
    end
    local items = {}
    if s.isMax then
        items[1] = { L.OV_RANK_MAX:format(s.rank), C.GOLD, GameFontHighlight }
    else
        items[1] = { L.OV_RANK_VALUE:format(s.rank), C.WHITE, GameFontHighlight }
        if s.threshold and s.threshold > 0 and s.earned then
            items[#items + 1] = { bar = s.earned / s.threshold, color = C.GOLD }
            items[#items + 1] = { L.OV_TO_NEXT:format(FormatNumber(s.earned), FormatNumber(s.threshold), s.rank + 1),
                C.SOFT }
        end
    end
    if s.total then
        items[#items + 1] = { L.OV_SEASON_TOTAL:format(FormatNumber(s.total)), C.SOFT }
    end
    local season = s.season or ns.CurrentSeason()
    if season and s.week then
        items[#items + 1] = { L.OV_SEASON_WEEK:format(season, s.week), C.SOFT }
    end
    return items
end

local function CapItems(v)
    local s = v.state
    local items = {}
    if s and s.isMax then
        items[1] = { L.MAX_REACHED, C.GOLD }
    elseif s and s.capRank and s.capTotal then
        if v.capped then
            items[1] = { L.OV_CAP_REACHED, C.RED }
            items[2] = { bar = 1, color = C.RED }
        else
            items[1] = { L.OV_CAP_LEFT:format(FormatNumber(s.weekLeft or 0)), C.WHITE }
            items[2] = { bar = s.total and s.total / s.capTotal or 0, color = C.BLUE }
        end
        items[3] = { L.OV_CAP_RANK:format(s.capRank, FormatNumber(s.capTotal)), C.SOFT }
    else
        items[1] = { L.OV_CAP_UNKNOWN, C.GREY }
    end
    local reset = ns.SecondsUntilWeeklyReset()
    if reset then
        items[#items + 1] = { L.OV_RESET_IN:format(ns.FormatTime(reset)), C.SOFT }
    end
    return items
end

local function BestItems(v)
    if #v.rows == 0 then
        return { { L.OV_BEST_NONE, C.GREY } }
    end
    local best = v.best
    if not best then
        return { { L.OV_BEST_EQUAL, C.SOFT } }
    end
    local items = { { UI.BGLabel(best.name, best.isHoliday), C.GREEN, GameFontHighlight } }
    if v.capped then
        items[2] = { L.OV_BEST_HPH:format(FormatNumber(best.hph)), C.WHITE }
    else
        items[2] = { L.OV_BEST_PPH:format(FormatNumber(best.pph)), C.WHITE }
        local s = v.state
        if best.winsNeeded and s and s.rank then
            items[3] = { L.OV_BEST_WINS:format(FormatNumber(best.winsNeeded), s.rank + 1), C.SOFT }
        end
    end
    return items
end

local function CtaItems(v)
    if v.holiday then
        local items = {
            { UI.BGLabel(v.holiday.name, true), C.GOLD, GameFontHighlight },
            { ns.BG.SourceText(v.holidaySource), C.SOFT },
        }
        local found = ns.BG.calendarHoliday
        if v.holidaySource == "calendar" and found and found.start and found.finish then
            items[3] = { L.OV_CTA_DATES:format(UI.CalendarText(found.start), UI.CalendarText(found.finish)), C.SOFT }
        end
        return items
    elseif v.holidaySource == "manual" then
        return { { L.OV_CTA_NONE, C.SOFT } }
    elseif ns.BG.calendarReady then
        return { { L.OV_CTA_NOT_FOUND, C.SOFT } }
    end
    return { { L.OV_CTA_UNKNOWN, C.GREY } }
end

local function QueueItems()
    local items = {}
    local now = time()
    local match = ns.Matches.Current()
    if match and not match.ended and match.since then
        local name = match.name or (match.key and ns.BG.Name(match.key)) or L.UNKNOWN
        items[#items + 1] = { L.OV_IN_MATCH:format(name, ns.FormatTime(math.max(now - match.since, 1))), C.GREEN }
    end
    for _, q in ipairs(ns.Queue.Current()) do
        local name = q.name or L.UNKNOWN
        if q.status == "confirm" then
            items[#items + 1] = { L.OV_INVITED:format(name), C.GOLD }
        else
            local text = L.OV_QUEUED:format(name, ns.FormatTime(math.max(now - (q.since or now), 1)))
            local usual = q.key and ns.Stats.QueueTime(q.key, ns.PlayerFaction())
            if usual then
                text = text .. " " .. L.OV_QUEUED_USUAL:format(ns.FormatTime(math.max(usual, 1)))
            end
            items[#items + 1] = { text, C.WHITE }
        end
    end
    if #items == 0 then
        items[1] = { L.OV_NOT_QUEUED, C.SOFT }
    end
    return items
end

local function FillToday(block, kills)
    local today, session = ns.Stats.Today(), ns.Stats.Session()
    local rows = {
        { L.OV_ROW_MATCHES, FormatNumber(today.matches), FormatNumber(session.matches) },
        { L.OV_ROW_RESULTS, today.wins .. " / " .. today.losses, session.wins .. " / " .. session.losses },
        { L.OV_ROW_POINTS, FormatNumber(today.points), FormatNumber(session.points) },
        { L.OV_ROW_HONOR, FormatNumber(today.honor), FormatNumber(session.honor) },
        { L.OV_ROW_KILLS, FormatNumber(kills.today), FormatNumber(session.kills) },
    }
    local cells = block.cells
    cells[0].label:SetText("")
    UI.Set(cells[0][1], L.OV_COL_TODAY, C.GOLD)
    UI.Set(cells[0][2], L.OV_COL_SESSION, C.GOLD)
    for r, row in ipairs(rows) do
        UI.Set(cells[r].label, row[1], C.SOFT)
        UI.Set(cells[r][1], row[2], C.WHITE)
        UI.Set(cells[r][2], row[3], C.WHITE)
    end
end

local function FillKills(block, kills)
    local values = {
        { L.OV_KILLS_TOTAL, kills.lifetime }, { L.OV_KILLS_TODAY, kills.today },
        { L.OV_KILLS_YESTERDAY, kills.yesterday }, { L.OV_KILLS_ACCOUNT, kills.account },
    }
    for i, pair in ipairs(values) do
        UI.Set(block.cells[i].label, pair[1], C.SOFT)
        UI.Set(block.cells[i].value, FormatNumber(pair[2]), C.WHITE)
    end
end

-- "Warsong Gulch, victory" then "+100 rank points, +244 honor, 12 HKs, 18 min".
local function LastItems()
    local m = ns.Matches.Last(nil, 1)[1]
    if not m then
        return { { L.OV_LAST_NONE, C.SOFT } }
    end
    local head = UI.BGLabel(ns.BG.Name(m.key), m.cta) .. ", " .. ns.Matches.ResultText(m.result)
    local parts = {}
    if m.seasonReset then
        parts[#parts + 1] = L.LINE_SEASON_RESET
    elseif m.gain then
        local points = L.LINE_POINTS:format("+" .. FormatNumber(m.gain))
        if m.capped then
            points = points .. " " .. L.LINE_CAPPED_MARK
        end
        parts[#parts + 1] = points
    end
    if m.honor then
        parts[#parts + 1] = L.LINE_HONOR:format("+" .. FormatNumber(m.honor))
    end
    local hk = m.hk or m.hkScore
    if hk then
        parts[#parts + 1] = L.LINE_KILLS:format(FormatNumber(hk))
    end
    if m.duration then
        parts[#parts + 1] = ns.FormatTime(m.duration)
    end
    local items = { { head, ns.Matches.ResultColor(m.result), GameFontHighlight } }
    if #parts > 0 then
        items[#items + 1] = { table.concat(parts, ", "), C.WHITE }
    end
    items[#items + 1] = { ns.FormatDate(m.time) .. ", " .. ns.CharacterName(m.char), C.SOFT }
    return items
end

local function WelcomeItems()
    local items = { { L.OV_WELCOME_TEXT, C.WHITE } }
    local imported = false
    for _, which in ipairs({ "hkf", "rpf" }) do
        local text, done = ns.Import.StateText(which)
        if done then
            imported = true
            items[#items + 1] = { text, C.SOFT }
        end
    end
    if not imported then
        items[#items + 1] = { L.OV_IMPORT_NONE, C.GREY }
    end
    local pending = ns.Import.PendingCount()
    if pending > 0 then
        items[#items + 1] = { L.IMPORT_RPF_PENDING:format(pending), C.GREY }
    end
    return items
end

local function Refresh(page)
    local v = ns.Stats.RankView()
    local kills = ns.Kills.Collect()
    Fill(page.rank, RankItems(v.state))
    Fill(page.cap, CapItems(v))
    Fill(page.best, BestItems(v))
    Fill(page.cta, CtaItems(v))
    Fill(page.queue, QueueItems())
    FillToday(page.today, kills)
    FillKills(page.kills, kills)
    Fill(page.last, LastItems())
    if ns.db.settings.window.welcomeDismissed then
        page.welcome:Hide()
    else
        Fill(page.welcome, WelcomeItems())
        page.welcome:Show()
    end
end

UI.RegisterTab({
    id = "overview", order = 1, label = L.TAB_OVERVIEW, tip = L.TAB_OVERVIEW_TIP,
    build = Build, refresh = Refresh, tick = true,
})
