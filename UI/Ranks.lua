-- Battle Ledger Forever: the Ranks tab.
--
-- One row per battleground: points of a win and of a loss (white when
-- measured, grey otherwise), matches for the next rank, rank points per hour
-- and win rate; the best battleground in green. Then the weekly cap, the
-- season, the rank table and the past weeks.

local _, ns = ...
local L = ns.L
local UI = ns.UI
local C = ns.COLORS

local MAX_ROWS = 10
local ROW = 17
local MAX_WEEKS = 4
local FormatNumber = ns.FormatNumber
local SIDE = math.floor((UI.CONTENT_WIDTH - 20) / 2)

local COLUMNS = {
    { key = "name", width = 200, gap = 8 },
    { key = "win", width = 60, justify = "RIGHT", gap = 8 },
    { key = "loss", width = 60, justify = "RIGHT", gap = 8 },
    { key = "need", width = 110, justify = "RIGHT", gap = 8 },
    { key = "pph", width = 80, justify = "RIGHT", gap = 8 },
    { key = "rate", width = 80, justify = "RIGHT", gap = 8 },
}

local CAP_COLUMNS = {
    { key = "name", width = SIDE - 200 },
    { key = "wins", width = 50, justify = "RIGHT" },
    { key = "matches", width = 60, justify = "RIGHT" },
    { key = "hours", width = 74, justify = "RIGHT" },
}

-- "5 W / 20 L", as Rank Points Forever.
local function NeedText(row)
    if not row.winsNeeded then
        return L.DASH
    elseif row.winsNeeded == 1 and row.lossesNeeded == 1 then
        return L.NEED_ANY
    elseif row.lossesNeeded then
        return L.NEED_BOTH:format(row.winsNeeded, row.lossesNeeded)
    end
    return L.NEED_WINS:format(row.winsNeeded)
end
UI.NeedText = NeedText

local function ScopeText(row)
    if row.pScope == "character" then
        return L.TIP_WINRATE_SCOPE_CHAR:format(row.pWins, row.pN)
    elseif row.pScope == "faction" then
        return L.TIP_WINRATE_SCOPE_FACTION:format(row.pWins, row.pN)
    end
    return L.TIP_WINRATE_SCOPE_ACCOUNT:format(row.pWins, row.pN)
end

-- Everything about a battleground: values, their sources, the formulas.
local function RowTip(row, v)
    UI.TipTitle(UI.BGLabel(row.name, row.isHoliday))
    if not row.canEnter then
        UI.TipLine(L.BG_LOCKED, C.RED)
    end
    if row.isHoliday then
        UI.TipLine(L.TIP_CTA_ON, C.GOLD)
    end
    UI.TipDouble(L.TIP_WIN_POINTS, FormatNumber(row.win), C.GOLD, UI.SourceColor(row.winSrc))
    UI.TipLine(UI.SourceText(row.winSrc, row.winN, row.winDetail))
    UI.TipDouble(L.TIP_LOSS_POINTS, FormatNumber(row.loss), C.GOLD, UI.SourceColor(row.lossSrc))
    UI.TipLine(UI.SourceText(row.lossSrc, row.lossN, row.lossDetail))
    if row.seed and row.seed.note then
        UI.TipLine(L["NOTE_" .. row.seed.note], C.ORANGE)
    end
    UI.TipDouble(L.TIP_PPH, FormatNumber(row.pph))
    UI.TipLine(L.TIP_PPH_FORMULA:format(FormatNumber(row.expected), ns.FormatTime(row.queue),
        ns.FormatTime(row.stay)))
    UI.TipDouble(L.COL_WINRATE, ns.FormatPercent(row.p))
    UI.TipLine(L.TIP_WINRATE)
    UI.TipLine(ScopeText(row))
    if v.bestSet[row] then
        UI.TipLine(v.capped and L.BG_BEST_HONOR_TIP or L.BG_BEST_TIP, C.GREEN)
    end
end

local function Build(page)
    local labels = {
        name = L.COL_BG, win = L.COL_WIN, loss = L.COL_LOSS, need = L.COL_NEED, pph = L.COL_PPH,
        rate = L.COL_WINRATE,
    }
    local tips = { pph = L.TIP_PPH, rate = L.TIP_WINRATE, win = L.TIP_WIN_POINTS, loss = L.TIP_LOSS_POINTS }
    page.header = UI.Header(page, COLUMNS, labels, tips)
    page.header:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    page.rows = {}
    for i = 1, MAX_ROWS do
        local row = CreateFrame("Button", nil, page)
        row:SetSize(UI.CONTENT_WIDTH, ROW)
        row:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -18 - (i - 1) * ROW)
        if i % 2 == 1 then
            local stripe = row:CreateTexture(nil, "BACKGROUND")
            stripe:SetAllPoints(row)
            UI.SetColor(stripe, C.WHITE, 0.04)
        end
        local highlight = row:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetAllPoints(row)
        UI.SetColor(highlight, C.WHITE, 0.08)
        UI.Cells(row, COLUMNS, "GameFontHighlight")
        UI.SetTip(row, function(self)
            if self.data then
                RowTip(self.data, page.view)
            end
        end)
        row:Hide()
        page.rows[i] = row
    end
    page.empty = UI.Text(page, "GameFontHighlight", C.GREY)
    page.empty:SetPoint("TOPLEFT", page, "TOPLEFT", 4, -22)
    page.empty:SetText(L.OV_BEST_NONE)
    page.legend = UI.Text(page, "GameFontHighlightSmall", C.GREY)

    -- Weekly cap (left).
    page.capTitle = UI.Text(page, "GameFontNormal")
    page.capTitle:SetText(L.RANKS_CAP)
    page.capText = UI.Text(page, "GameFontHighlightSmall")
    page.capText:SetWidth(SIDE)
    local capLabels = { name = "", wins = L.COL_CAP_WINS, matches = L.COL_CAP_MATCHES, hours = L.COL_CAP_HOURS }
    local capTips = { wins = L.TIP_CAP_ESTIMATE, matches = L.TIP_CAP_ESTIMATE, hours = L.TIP_CAP_ESTIMATE }
    page.capHeader = UI.Header(page, CAP_COLUMNS, capLabels, capTips)
    page.capRows = {}
    for i = 1, MAX_ROWS do
        local row = CreateFrame("Frame", nil, page)
        row:SetSize(SIDE, 14)
        UI.Cells(row, CAP_COLUMNS)
        page.capRows[i] = row
    end

    -- Season (right).
    page.seasonTitle = UI.Text(page, "GameFontNormal")
    page.seasonTitle:SetText(L.RANKS_SEASON)
    page.seasonLine = UI.Text(page, "GameFontHighlightSmall")
    page.tableTitle = UI.Text(page, "GameFontNormalSmall")
    page.tableText = UI.Text(page, "GameFontHighlightSmall")
    page.tableText:SetWidth(SIDE)
    page.weeksTitle = UI.Text(page, "GameFontNormalSmall")
    page.weeksTitle:SetText(L.RANKS_WEEKS)
    page.weeks = {}
    for i = 1, MAX_WEEKS do
        local line = CreateFrame("Frame", nil, page)
        line:SetSize(SIDE, 14)
        line.text = UI.Cell(line, SIDE, "LEFT")
        line.text:SetPoint("LEFT", line, "LEFT", 0, 0)
        UI.SetTip(line, function(self)
            local week = self.week
            if not week then
                return
            end
            UI.TipTitle(self.text:GetText())
            if week.cta then
                UI.TipLine(L.TIP_WEEK_CTA:format((week.cta:gsub(";", ", "))))
            end
            if week.ctaStart and week.ctaEnd then
                UI.TipLine(L.TIP_WEEK_CTA_DATES:format(UI.CalendarText(week.ctaStart), UI.CalendarText(week.ctaEnd)))
            end
            if week.prevCapRank then
                UI.TipLine(L.TIP_WEEK_PREV_CAP:format(week.prevCapRank))
            end
            if week.ctaSource then
                local sources = {}
                for source in (week.ctaSource .. ";"):gmatch("(.-);") do
                    sources[#sources + 1] = ns.BG.SourceText(source)
                end
                UI.TipLine(L.TIP_WEEK_SOURCE:format(table.concat(sources, ", ")))
            end
        end)
        page.weeks[i] = line
    end
    page.noWeeks = UI.Text(page, "GameFontHighlightSmall", C.GREY)
    page.noWeeks:SetText(L.RANKS_NO_WEEKS)

    -- Call to Arms set by hand, and "Forget the measures".
    page.ctaButton = UI.Button(page, L.BTN_CTA, function(self)
        local _, all = ns.BG.List()
        local override = ns.db.ctaOverride
        local items = {
            { text = L.CTA_MENU_AUTO, checked = type(override) ~= "table", arg = "auto" },
            { text = L.CTA_MENU_NONE, checked = type(override) == "table" and override.none, arg = "none" },
        }
        for _, bg in ipairs(all) do
            items[#items + 1] = {
                text = UI.BGLabel(bg.name), arg = bg.name,
                checked = type(override) == "table" and not override.none and override.key == bg.key,
            }
        end
        for _, item in ipairs(items) do
            local arg = item.arg
            item.func = function()
                local _, message = ns.BG.ApplyOverride(arg)
                if message then
                    ns.Print(message)
                end
                UI.Refresh()
            end
        end
        page.menu = UI.Menu(self, items)
    end)
    page.ctaButton:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 0, 2)
    UI.SetTip(page.ctaButton, { L.BTN_CTA, L.BTN_CTA_TIP })
    page.forget = UI.ConfirmButton(page, L.BTN_FORGET, function()
        ns.Stats.Forget()
        ns.Print(L.FORGET_DONE)
        UI.Refresh()
    end)
    page.forget:SetPoint("LEFT", page.ctaButton, "RIGHT", 8, 0)
    UI.SetTip(page.forget, { L.BTN_FORGET, L.BTN_FORGET_TIP })
end

local function FillRow(row, data, v)
    row.data = data
    local cells = row.cells
    local locked = not data.canEnter
    local nameColor = C.WHITE
    if locked then
        nameColor = C.GREY
    elseif v.bestSet[data] then
        nameColor = C.GREEN
    elseif data.isHoliday then
        nameColor = C.GOLD
    end
    UI.Set(cells.name, UI.BGLabel(data.name, data.isHoliday), nameColor)
    UI.Set(cells.win, FormatNumber(data.win), locked and C.GREY or UI.SourceColor(data.winSrc))
    UI.Set(cells.loss, FormatNumber(data.loss), locked and C.GREY or UI.SourceColor(data.lossSrc))
    UI.Set(cells.need, NeedText(data), locked and C.GREY or (v.bestSet[data] and C.GREEN or C.WHITE))
    local measured = data.winSrc == "measured" and data.lossSrc == "measured"
    UI.Set(cells.pph, FormatNumber(data.pph), (locked or not measured) and C.GREY or C.WHITE)
    UI.Set(cells.rate, ns.FormatPercent(data.p), (locked or data.pN == 0) and C.GREY or C.WHITE)
end

local function CapText(v)
    local s = v.state
    local reset = ns.FormatTime(ns.SecondsUntilWeeklyReset())
    if s and s.isMax then
        return L.MAX_REACHED, C.GOLD
    elseif v.capped then
        return L.RANKS_CAP_DONE:format(reset), C.RED
    elseif s and s.capRank and s.capTotal and s.weekLeft then
        return L.RANKS_CAP_LEFT:format(FormatNumber(s.weekLeft), s.capRank, FormatNumber(s.capTotal), reset), C.WHITE
    end
    return L.RANKS_CAP_UNKNOWN, C.GREY
end

-- "1: 750, 2: 1,650, ...": the current rank in gold, the cap in blue.
local function RankTableText(s)
    local parts = {}
    local maxRank = (s and s.maxRank) or ns.D.MAX_RANK
    for rank = 1, maxRank do
        local total = ns.Rank.TotalForRank(rank)
        if total then
            local text = rank .. L.COLON .. FormatNumber(total)
            if s and s.rank == rank then
                text = ns.Colorize(text, C.GOLD)
            elseif s and s.capRank == rank then
                text = ns.Colorize(text, C.BLUE)
            end
            parts[#parts + 1] = text
        end
    end
    return table.concat(parts, ", ")
end

local function Refresh(page)
    local v = ns.Stats.RankView()
    page.view = v
    local y = -18
    for i, row in ipairs(page.rows) do
        local data = v.rows[i]
        if data then
            FillRow(row, data, v)
            row:Show()
            y = -18 - i * ROW
        else
            row.data = nil
            row:Hide()
        end
    end
    page.empty:SetShown(#v.rows == 0)
    if #v.rows == 0 then
        y = -40
    end
    page.legend:ClearAllPoints()
    page.legend:SetPoint("TOPLEFT", page, "TOPLEFT", 4, y - 4)
    page.legend:SetText(L.RANKS_LEGEND)
    y = y - 26

    -- Weekly cap.
    local top = y
    page.capTitle:ClearAllPoints()
    page.capTitle:SetPoint("TOPLEFT", page, "TOPLEFT", 4, y)
    y = y - 18
    local text, color = CapText(v)
    page.capText:ClearAllPoints()
    page.capText:SetPoint("TOPLEFT", page, "TOPLEFT", 4, y)
    UI.Set(page.capText, text, color)
    y = y - math.max(14, math.ceil(page.capText:GetStringHeight() or 14)) - 6
    local showCap = v.weekLeft and v.weekLeft > 0 and not v.capped
    page.capHeader:SetShown(showCap and true or false)
    local shown = 0
    if showCap then
        page.capHeader:ClearAllPoints()
        page.capHeader:SetPoint("TOPLEFT", page, "TOPLEFT", 0, y)
        y = y - 16
        for _, data in ipairs(v.rows) do
            if data.canEnter and shown < MAX_ROWS then
                shown = shown + 1
                local row = page.capRows[shown]
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", page, "TOPLEFT", 0, y)
                UI.Set(row.cells.name, UI.BGLabel(data.name, data.isHoliday), v.bestSet[data] and C.GREEN or C.WHITE)
                UI.Set(row.cells.wins, FormatNumber(data.capWins), C.WHITE)
                UI.Set(row.cells.matches, FormatNumber(data.capMatches), C.SOFT)
                UI.Set(row.cells.hours, data.capHours and ns.FormatTime(data.capHours * 3600) or L.DASH, C.SOFT)
                row:Show()
                y = y - 14
            end
        end
    end
    for i = shown + 1, MAX_ROWS do
        page.capRows[i]:Hide()
    end

    -- Season, rank table and past weeks.
    local x = SIDE + 20
    y = top
    page.seasonTitle:ClearAllPoints()
    page.seasonTitle:SetPoint("TOPLEFT", page, "TOPLEFT", x, y)
    y = y - 18
    local s = v.state
    local season = (s and s.season) or ns.CurrentSeason()
    if season and s and s.week then
        page.seasonLine:SetText(L.RANKS_SEASON_LINE:format(season, s.week))
        page.seasonLine:ClearAllPoints()
        page.seasonLine:SetPoint("TOPLEFT", page, "TOPLEFT", x, y)
        page.seasonLine:Show()
        y = y - 16
    else
        page.seasonLine:Hide()
    end
    page.tableText:SetText(RankTableText(s))
    page.tableTitle:SetText(ns.Rank.tableSource == "builtin" and L.RANKS_TABLE_BUILTIN or L.RANKS_TABLE)
    page.tableTitle:ClearAllPoints()
    page.tableTitle:SetPoint("TOPLEFT", page, "TOPLEFT", x, y)
    y = y - 14
    page.tableText:ClearAllPoints()
    page.tableText:SetPoint("TOPLEFT", page, "TOPLEFT", x, y)
    y = y - math.max(14, math.ceil(page.tableText:GetStringHeight() or 14)) - 8
    page.weeksTitle:ClearAllPoints()
    page.weeksTitle:SetPoint("TOPLEFT", page, "TOPLEFT", x, y)
    y = y - 16
    local weeks = ns.Rank.Weeks()
    for i, line in ipairs(page.weeks) do
        local item = weeks[i]
        if item then
            local week = item.data
            local resetText = L.RANKS_WEEK_DATE:format(ns.FormatDate(item.key, L.DATE_DAY))
            local label = resetText
            if week.seasonWeek and week.capRank then
                label = L.RANKS_WEEK_LINE:format(week.seasonWeek, week.capRank) .. " (" .. resetText .. ")"
            end
            line.week = week
            UI.Set(line.text, label, week.cta and C.WHITE or C.SOFT)
            line:ClearAllPoints()
            line:SetPoint("TOPLEFT", page, "TOPLEFT", x, y)
            line:Show()
            y = y - 14
        else
            line.week = nil
            line:Hide()
        end
    end
    page.noWeeks:SetShown(#weeks == 0)
    page.noWeeks:ClearAllPoints()
    page.noWeeks:SetPoint("TOPLEFT", page, "TOPLEFT", x, y)
end

UI.RegisterTab({
    id = "ranks", order = 2, label = L.TAB_RANKS, tip = L.TAB_RANKS_TIP,
    build = Build, refresh = Refresh,
})
