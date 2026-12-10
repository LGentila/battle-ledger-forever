-- Battle Ledger Forever: the Summary tab.
--
-- Four blocks and a status line: the rank, the weekly cap, where to play
-- (the panel of Rank Points Forever, with the rank points per hour) and
-- today. The details are in the tooltips. When the weekly cap is reached,
-- "where to play" is sorted by honor per hour. The first time, a welcome
-- text takes the place of the first two blocks. Never a "?": estimates are
-- in grey.

local _, ns = ...
local L = ns.L
local UI = ns.UI
local C = ns.COLORS

local FormatNumber = ns.FormatNumber
local W = UI.CONTENT_WIDTH
local ROW = 16
local BADGE = 36
local TEXT_X = BADGE + 10
local RANK_HEIGHT = 54
local MAX_TODAY_LINES = 12

-- "Where to play": the name, then three values (win / loss, points per
-- hour, matches for the next rank; or honor per match and per hour).
local COLUMNS = {
    { key = "name", width = W - 16 - 70 - 58 - 84 - 3 * 6, gap = 6 },
    { key = "a", width = 70, justify = "RIGHT", gap = 6 },
    { key = "b", width = 58, justify = "RIGHT", gap = 6 },
    { key = "c", width = 84, justify = "RIGHT", gap = 6 },
}

-- "+485" for a gain, "0" for nothing.
local function Signed(n)
    n = ns.Number(n)
    if n and n > 0 then
        return "+" .. FormatNumber(n)
    end
    return FormatNumber(n or 0)
end

-- "Wed 12/16": the day of the week in the language of the game (date()
-- would give it in English).
local function WeekdayDate(t)
    local names = {}
    for name in L.WEEKDAYS:gmatch("%S+") do
        names[#names + 1] = name
    end
    local wday = date("*t", t).wday
    return (names[wday] or "") .. " " .. date(L.DATE_DAY, t)
end

---------------------------------------------------------------------------
-- Call to Arms: the line under "where to play", its menu and tooltip
---------------------------------------------------------------------------
local function CtaMenu(owner)
    local _, all = ns.BG.List()
    local override = ns.db.ctaOverride
    local manual = type(override) == "table"
    local items = {
        { title = true, text = L.SUM_CTA_TITLE },
        { text = L.CTA_MENU_AUTO, radio = true, checked = not manual, arg = "auto" },
        { text = L.CTA_MENU_NONE, radio = true, checked = manual and override.none, arg = "none" },
    }
    for _, bg in ipairs(all) do
        items[#items + 1] = {
            text = bg.name, radio = true, arg = bg.name,
            checked = manual and not override.none and override.key == bg.key,
        }
    end
    for _, item in ipairs(items) do
        local arg = item.arg
        if arg then
            item.func = function()
                local _, message = ns.BG.ApplyOverride(arg)
                if message then
                    ns.Print(message)
                end
                UI.Refresh()
            end
        end
    end
    UI.ContextMenu(owner, items)
end

local function CtaText(v)
    if v.holiday then
        return L.SUM_CTA:format(UI.BGLabel(v.holiday.name, true))
    elseif v.holidaySource == "manual" or ns.BG.calendarReady then
        return L.SUM_CTA:format(L.SUM_CTA_NONE)
    end
    return L.SUM_CTA:format(L.SUM_CTA_UNKNOWN)
end

local function CtaTip()
    local v = ns.Stats.RankView()
    UI.TipTitle(L.SUM_CTA_TITLE)
    if v.holiday then
        UI.TipLine(UI.BGLabel(v.holiday.name, true), C.GOLD)
        UI.TipLine(ns.BG.SourceText(v.holidaySource))
        local found = ns.BG.calendarHoliday
        if v.holidaySource == "calendar" and found and found.start and found.finish then
            UI.TipLine(L.SUM_CTA_DATES:format(UI.CalendarText(found.start), UI.CalendarText(found.finish)))
        end
    elseif v.holidaySource == "manual" then
        UI.TipLine(L.SUM_CTA_SET_NONE)
    elseif ns.BG.calendarReady then
        UI.TipLine(L.SUM_CTA_NOT_FOUND)
    else
        UI.TipLine(L.SUM_CTA_WAIT, C.GREY)
    end
    UI.TipLine(L.SUM_CTA_CLICK, C.GREY)
end

---------------------------------------------------------------------------
-- Rank
---------------------------------------------------------------------------
local function FactionBadge(texture)
    local faction = ns.PlayerFaction()
    if faction == "Alliance" or faction == "Horde" then
        texture:SetTexture("Interface\\TargetingFrame\\UI-PVP-" .. faction)
        texture:SetTexCoord(0, 0.65625, 0, 0.65625)
    else
        texture:SetTexture(ns.ICON)
        texture:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    end
end

-- The rank, the season total, the next rank and the rank table in two
-- columns: your rank in gold, the weekly cap in blue.
local function RankTip()
    local s = ns.Rank.GetState()
    if not (s and s.rank) then
        UI.TipTitle(L.SUM_RANK_NONE)
        UI.TipLine(L.SUM_RANK_UNREAD)
        return
    end
    UI.TipTitle(L.SUM_RANK:format(s.rank))
    if s.total then
        UI.TipDouble(L.TIP_SEASON_TOTAL, FormatNumber(s.total))
    end
    if s.isMax then
        UI.TipLine(L.MAX_REACHED, C.GOLD)
    elseif s.remaining then
        UI.TipDouble(L.SUM_RANK:format(s.rank + 1), L.TIP_IN_POINTS:format(FormatNumber(s.remaining)))
    end
    UI.TipGap()
    UI.TipLine(ns.Rank.tableSource == "builtin" and L.RANKS_TABLE_BUILTIN or L.RANKS_TABLE, C.GOLD)
    local maxRank = s.maxRank or ns.D.MAX_RANK
    local half = math.ceil(maxRank / 2)
    local function Cell(rank)
        local total = rank <= maxRank and ns.Rank.TotalForRank(rank)
        if not total then
            return "", C.WHITE
        end
        local color = C.WHITE
        if rank == s.rank then
            color = C.GOLD
        elseif rank == s.capRank then
            color = C.BLUE
        end
        return rank .. L.COLON .. FormatNumber(total), color
    end
    for i = 1, half do
        local left, leftColor = Cell(i)
        local right, rightColor = Cell(i + half)
        UI.TipDouble(left, right, leftColor, rightColor)
    end
    UI.TipLine(L.TIP_TABLE_LEGEND, C.GREY)
end

local function BuildRank(page)
    local b = CreateFrame("Button", nil, page)
    b:SetSize(W, RANK_HEIGHT)
    b:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    b.badge = b:CreateTexture(nil, "ARTWORK")
    b.badge:SetSize(BADGE, BADGE)
    b.badge:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -2)
    b.title = UI.Text(b, "GameFontNormalLarge")
    b.title:SetPoint("TOPLEFT", b, "TOPLEFT", TEXT_X, -2)
    b.season = UI.Text(b, "GameFontHighlightSmall", C.SOFT)
    b.season:SetPoint("BOTTOMLEFT", b.title, "BOTTOMRIGHT", 8, 1)
    b.total = UI.Text(b, "GameFontHighlightSmall", C.SOFT, "RIGHT")
    b.total:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, -5)
    b.bar = UI.ProgressBar(b, W - TEXT_X - 3, 14)
    b.bar:SetPoint("TOPLEFT", b, "TOPLEFT", TEXT_X, -23)
    b.next = UI.Text(b, "GameFontHighlightSmall", C.SOFT)
    b.next:SetPoint("TOPLEFT", b, "TOPLEFT", TEXT_X, -42)
    UI.SetTip(b, RankTip)
    page.rank = b
end

local function FillRank(b, v)
    local s = v.state
    FactionBadge(b.badge)
    if not (s and s.rank) then
        b.title:SetText(L.SUM_RANK_NONE)
        b.season:SetText("")
        b.total:SetText("")
        b.bar:SetProgress(0)
        UI.Set(b.next, L.SUM_RANK_UNREAD, C.GREY)
        return
    end
    b.title:SetText(L.SUM_RANK:format(s.rank))
    local season = s.season or ns.CurrentSeason()
    b.season:SetText((season and s.week) and L.SUM_SEASON_WEEK:format(season, s.week) or "")
    b.total:SetText(s.total and L.SUM_SEASON_TOTAL:format(FormatNumber(s.total)) or "")
    if s.isMax then
        b.bar:SetProgress(1, C.GOLD, FormatNumber(s.total))
        UI.Set(b.next, L.MAX_REACHED, C.GOLD)
    elseif s.threshold and s.threshold > 0 and s.earned then
        b.bar:SetProgress(s.earned / s.threshold, C.GOLD,
            FormatNumber(s.earned) .. " / " .. FormatNumber(s.threshold))
        UI.Set(b.next, s.remaining and L.SUM_NEXT:format(s.rank + 1, FormatNumber(s.remaining)) or "", C.SOFT)
    else
        b.bar:SetProgress(0)
        b.next:SetText("")
    end
end

---------------------------------------------------------------------------
-- Weekly cap
---------------------------------------------------------------------------
-- The cap, what is left, the reset, what each battleground needs to reach
-- it, and the past weeks.
local function CapTip(v)
    v = v or ns.Stats.RankView()
    local s = v.state
    UI.TipTitle(L.SUM_CAP)
    if s and s.isMax then
        UI.TipLine(L.MAX_REACHED, C.GOLD)
    elseif not (s and s.capRank and s.capTotal) then
        UI.TipLine(L.SUM_CAP_UNKNOWN, C.GREY)
    else
        UI.TipDouble(L.TIP_CAP, L.TIP_CAP_VALUE:format(s.capRank, FormatNumber(s.capTotal)))
        if v.capped then
            UI.TipDouble(L.TIP_LEFT, L.SUM_CAP_DONE, C.GOLD, C.RED)
        elseif s.weekLeft then
            UI.TipDouble(L.TIP_LEFT, L.TIP_POINTS:format(FormatNumber(s.weekLeft)))
        end
    end
    local reset = ns.SecondsUntilWeeklyReset()
    if reset then
        UI.TipDouble(L.TIP_RESET, L.TIP_RESET_VALUE:format(WeekdayDate(time() + reset), ns.FormatTime(reset)))
    end
    if not v.capped and v.weekLeft and v.weekLeft > 0 then
        UI.TipGap()
        UI.TipLine(L.TIP_TO_REACH, C.GOLD)
        for _, row in ipairs(v.rows) do
            if row.canEnter then
                local right = L.TIP_NO_POINTS
                if row.capWins then
                    right = L.TIP_TO_REACH_ROW:format(FormatNumber(row.capWins), FormatNumber(row.capMatches),
                        row.capHours and ns.FormatTime(row.capHours * 3600) or L.DASH)
                end
                UI.TipDouble(UI.BGLabel(row.name, row.isHoliday), right, v.bestSet[row] and C.GREEN or C.WHITE,
                    C.WHITE)
            end
        end
        UI.TipLine(L.TIP_CAP_ESTIMATE, C.GREY)
    end
    local weekKey, shown = ns.WeekKey(), 0
    for _, item in ipairs(ns.Rank.Weeks()) do
        local week = item.data
        if shown < 4 and item.key ~= weekKey and tonumber(week.seasonWeek) and tonumber(week.capRank) then
            if shown == 0 then
                UI.TipGap()
                UI.TipLine(L.TIP_PAST_WEEKS, C.GOLD)
            end
            shown = shown + 1
            UI.TipDouble(L.TIP_WEEK:format(week.seasonWeek), L.TIP_WEEK_CAP:format(week.capRank), C.SOFT, C.WHITE)
        end
    end
end

local function BuildCap(page)
    local b = CreateFrame("Button", nil, page)
    b:SetSize(W, 52)
    b.title = UI.Text(b, "GameFontNormal")
    b.title:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
    b.reset = UI.Text(b, "GameFontHighlightSmall", C.SOFT, "RIGHT")
    b.reset:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, -1)
    b.bar = UI.ProgressBar(b, W - 6, 14)
    b.bar:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -19)
    b.hint = UI.Text(b, "GameFontHighlightSmall", C.SOFT)
    b.hint:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -38)
    b.hint:SetWidth(W)
    UI.SetTip(b, function()
        CapTip(page.view)
    end)
    page.cap = b
end

local function FillCap(b, v)
    local s = v.state
    local reset = ns.SecondsUntilWeeklyReset()
    b.reset:SetText(reset and L.SUM_RESET:format(ns.FormatTime(reset)) or "")
    local hint = ""
    if s and s.isMax then
        b.title:SetText(L.SUM_CAP)
        b.bar:SetProgress(1, C.GOLD, L.MAX_REACHED)
        hint = L.SUM_MAX_TEXT
    elseif s and s.capRank and s.capTotal then
        b.title:SetText(L.SUM_CAP_RANK:format(s.capRank))
        if v.capped then
            b.bar:SetProgress(1, C.RED, L.SUM_CAP_DONE)
            hint = L.SUM_CAP_DONE_TEXT
        else
            b.bar:SetProgress(s.total and s.total / s.capTotal or 0, C.BLUE,
                L.SUM_CAP_LEFT:format(FormatNumber(s.weekLeft or 0)))
            local best = v.best
            if best and best.capMatches then
                hint = L.SUM_CAP_BEST:format(best.name, FormatNumber(best.capMatches),
                    best.capHours and ns.FormatTime(best.capHours * 3600) or L.DASH)
            end
        end
    else
        b.title:SetText(L.SUM_CAP)
        b.bar:SetProgress(0, C.BLUE, L.SUM_CAP_UNKNOWN)
    end
    UI.Set(b.hint, hint, C.SOFT)
    b:SetHeight(40 + math.max(12, math.ceil(b.hint:GetStringHeight() or 12)))
end

---------------------------------------------------------------------------
-- Where to play
---------------------------------------------------------------------------
local function ScopeText(row)
    if row.pScope == "character" then
        return L.TIP_WINRATE_SCOPE_CHAR:format(row.pWins, row.pN)
    elseif row.pScope == "faction" then
        return L.TIP_WINRATE_SCOPE_FACTION:format(row.pWins, row.pN)
    end
    return L.TIP_WINRATE_SCOPE_ACCOUNT:format(row.pWins, row.pN)
end

local function CommunityPoints(key)
    if ns.Share.ContributorCount() == 0 then
        return nil
    end
    local win = ns.Share.CommunityValue(key, "points", "win")
    local loss = ns.Share.CommunityValue(key, "points", "loss")
    if win or loss then
        return FormatNumber(win) .. " / " .. FormatNumber(loss)
    end
    return nil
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
    if v.capped then
        UI.TipDouble(L.TIP_HONOR_WIN, FormatNumber(row.honorWin), C.GOLD, UI.SourceColor(row.honorWinSrc))
        UI.TipDouble(L.TIP_HONOR_LOSS, FormatNumber(row.honorLoss), C.GOLD, UI.SourceColor(row.honorLossSrc))
        UI.TipDouble(L.TIP_HPH, FormatNumber(row.hph))
        UI.TipLine(L.TIP_HPH_FORMULA:format(FormatNumber(row.expectedHonor), ns.FormatTime(row.queue),
            ns.FormatTime(row.stay)))
    else
        UI.TipDouble(L.RES_WIN, FormatNumber(row.win), C.GOLD, UI.SourceColor(row.winSrc))
        UI.TipLine(UI.SourceText(row.winSrc, row.winN, row.winDetail))
        UI.TipDouble(L.RES_LOSS, FormatNumber(row.loss), C.GOLD, UI.SourceColor(row.lossSrc))
        UI.TipLine(UI.SourceText(row.lossSrc, row.lossN, row.lossDetail))
        if row.seed and row.seed.note then
            UI.TipLine(L["NOTE_" .. row.seed.note], C.ORANGE)
        end
        UI.TipDouble(L.TIP_PPH, FormatNumber(row.pph))
        UI.TipLine(L.TIP_PPH_FORMULA:format(FormatNumber(row.expected), ns.FormatTime(row.queue),
            ns.FormatTime(row.stay)))
    end
    UI.TipDouble(L.TIP_WINRATE, ns.FormatPercent(row.p))
    UI.TipLine(ScopeText(row))
    local community = CommunityPoints(row.key)
    if community then
        UI.TipDouble(L.TIP_COMMUNITY, community, C.GOLD, C.BLUE)
    end
    UI.TipGap()
    if v.bestSet[row] then
        UI.TipLine(v.capped and L.BG_BEST_HONOR_TIP or L.BG_BEST_TIP, C.GREEN)
    end
    UI.TipLine(L.SUM_ROW_CLICK, C.GREY)
end

local function BuildWhere(page)
    page.whereTitle = UI.Text(page, "GameFontNormal")
    local inset = UI.Inset(page)
    inset:SetSize(W, 40)
    page.whereInset = inset
    local header = CreateFrame("Frame", nil, inset)
    header:SetSize(W - 16, ROW)
    header:SetPoint("TOPLEFT", inset, "TOPLEFT", 8, -5)
    UI.Cells(header, COLUMNS, "GameFontNormalSmall", 0)
    page.whereHeader = header
    page.whereRows = {}
    page.whereEmpty = UI.Text(inset, "GameFontHighlightSmall", C.GREY)
    page.whereEmpty:SetPoint("TOPLEFT", inset, "TOPLEFT", 8, -5 - ROW)
    page.whereEmpty:SetText(L.SUM_NO_BG)

    page.cta = CreateFrame("Button", nil, page)
    page.cta:SetSize(W - 120, 14)
    page.cta.text = UI.Text(page.cta, "GameFontHighlightSmall")
    page.cta.text:SetPoint("LEFT", page.cta, "LEFT", 0, 0)
    page.cta:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    page.cta:SetScript("OnClick", function(self)
        CtaMenu(self)
    end)
    UI.SetTip(page.cta, CtaTip)
    page.legend = UI.Text(page, "GameFontDisableSmall", nil, "RIGHT")
    page.legend:SetText(L.SUM_GREY)
end

local function WhereRow(page, i)
    local row = page.whereRows[i]
    if row then
        return row
    end
    row = CreateFrame("Button", nil, page.whereInset)
    row:SetSize(W - 16, ROW)
    row:SetPoint("TOPLEFT", page.whereInset, "TOPLEFT", 8, -5 - i * ROW)
    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints(row)
    UI.SetColor(highlight, C.WHITE, 0.08)
    UI.Cells(row, COLUMNS, "GameFontHighlightSmall", 0)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            CtaMenu(self)
        end
    end)
    UI.SetTip(row, function(self)
        if self.data then
            RowTip(self.data, page.view)
        end
    end)
    page.whereRows[i] = row
    return row
end

local function FillWhereRow(row, data, v)
    row.data = data
    local cells = row.cells
    local locked = not data.canEnter
    local best = v.bestSet[data]
    local nameColor = C.WHITE
    if locked then
        nameColor = C.GREY
    elseif best then
        nameColor = C.GREEN
    elseif data.isHoliday then
        nameColor = C.GOLD
    end
    UI.Set(cells.name, UI.BGLabel(data.name, data.isHoliday), nameColor)
    local valueColor = locked and C.GREY or (best and C.GREEN or C.WHITE)
    if v.capped then
        UI.Set(cells.a, FormatNumber(data.expectedHonor), locked and C.GREY or C.WHITE)
        UI.Set(cells.b, FormatNumber(data.hph), valueColor)
        cells.c:SetText("")
        return
    end
    -- Each value white when measured, grey when estimated.
    local winColor = locked and C.GREY or UI.SourceColor(data.winSrc)
    local lossColor = locked and C.GREY or UI.SourceColor(data.lossSrc)
    UI.Set(cells.a, ns.Colorize(FormatNumber(data.win), winColor) .. " / " .. ns.Colorize(FormatNumber(data.loss),
        lossColor), C.WHITE)
    local measured = data.winSrc == "measured" and data.lossSrc == "measured"
    UI.Set(cells.b, FormatNumber(data.pph), (locked or not measured) and C.GREY or C.WHITE)
    UI.Set(cells.c, UI.NeedText(data), valueColor)
end

local function FillWhere(page, v, y)
    page.whereTitle:ClearAllPoints()
    page.whereTitle:SetPoint("TOPLEFT", page, "TOPLEFT", 0, y)
    page.whereTitle:SetText(v.capped and L.SUM_WHERE_HONOR or L.SUM_WHERE)
    y = y - 16
    local h, s = page.whereHeader.cells, v.state
    UI.Set(h.name, L.COL_BG, C.GOLD)
    local rows = v.rows
    if v.capped then
        UI.Set(h.a, L.COL_HPM, C.GOLD)
        UI.Set(h.b, L.COL_HPH, C.GOLD)
        h.c:SetText("")
        rows = {}
        for i, row in ipairs(v.rows) do
            rows[i] = row
        end
        table.sort(rows, function(a, b)
            if (a.hph or 0) ~= (b.hph or 0) then
                return (a.hph or 0) > (b.hph or 0)
            end
            return tostring(a.name) < tostring(b.name)
        end)
    else
        UI.Set(h.a, L.COL_WL, C.GOLD)
        UI.Set(h.b, L.COL_PPH, C.GOLD)
        UI.Set(h.c, (s and s.rank and not s.isMax) and L.SUM_RANK:format(s.rank + 1) or "", C.GOLD)
    end
    for i, data in ipairs(rows) do
        local row = WhereRow(page, i)
        FillWhereRow(row, data, v)
        row:Show()
    end
    for i = #rows + 1, #page.whereRows do
        page.whereRows[i].data = nil
        page.whereRows[i]:Hide()
    end
    page.whereEmpty:SetShown(#rows == 0)
    local height = 10 + ROW * (math.max(#rows, 1) + 1)
    page.whereInset:ClearAllPoints()
    page.whereInset:SetPoint("TOPLEFT", page, "TOPLEFT", 0, y)
    page.whereInset:SetHeight(height)
    y = y - height - 4
    page.cta:ClearAllPoints()
    page.cta:SetPoint("TOPLEFT", page, "TOPLEFT", 2, y)
    page.cta.text:SetText(CtaText(v))
    page.legend:ClearAllPoints()
    page.legend:SetPoint("TOPRIGHT", page, "TOPRIGHT", -2, y - 1)
    return y - 18
end

---------------------------------------------------------------------------
-- Today
---------------------------------------------------------------------------
-- "Warsong Gulch, victory, +150 points, 25 min ago".
local function LastText()
    local m = ns.Matches.Last(ns.charKey, 1)[1]
    if not m then
        return L.SUM_LAST_NONE
    end
    local parts = { UI.BGLabel(ns.BG.Name(m.key), m.cta), ns.Matches.ResultText(m.result) }
    if m.gain and not m.seasonReset then
        parts[#parts + 1] = L.TIP_POINTS:format(Signed(m.gain))
    end
    if m.time then
        parts[#parts + 1] = L.SUM_AGO:format(ns.FormatTime(math.max(time() - m.time, 60)))
    end
    return L.SUM_LAST:format(table.concat(parts, ", "))
end

-- The matches of the day, the session and the honorable kills.
local function TodayTip()
    UI.TipTitle(L.SUM_TODAY)
    local list = ns.Stats.TodayMatches()
    if #list == 0 then
        UI.TipLine(L.TIP_TODAY_NONE, C.GREY)
    end
    local first = math.max(1, #list - MAX_TODAY_LINES + 1)
    if first > 1 then
        UI.TipLine(L.TIP_TODAY_EARLIER:format(first - 1), C.GREY)
    end
    for i = first, #list do
        local m = list[i]
        local left = ns.FormatDate(m.time, "%H:%M") .. " " .. UI.BGLabel(ns.BG.Name(m.key), m.cta) .. ", "
            .. ns.Matches.ResultText(m.result)
        UI.TipDouble(left, m.gain and Signed(m.gain) or L.DASH, ns.Matches.ResultColor(m.result), C.WHITE)
    end
    local session = ns.Stats.Session()
    UI.TipGap()
    UI.TipLine(L.TIP_SESSION, C.GOLD)
    UI.TipDouble(L.TIP_SESSION_ROW, FormatNumber(session.matches) .. ", " .. Signed(session.points))
    local kills = ns.Kills.Collect()
    UI.TipGap()
    UI.TipLine(L.TIP_KILLS, C.GOLD)
    UI.TipDouble(L.KILLS_TOTAL, FormatNumber(kills.lifetime))
    UI.TipDouble(L.KILLS_YESTERDAY, FormatNumber(kills.yesterday))
    UI.TipDouble(L.KILLS_ACCOUNT, FormatNumber(kills.account))
end

local function BuildToday(page)
    local b = CreateFrame("Button", nil, page)
    b:SetSize(W, 68)
    b.title = UI.Text(b, "GameFontNormal")
    b.title:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
    b.title:SetText(L.SUM_TODAY)
    b.cells = {}
    local width = math.floor((W - 4 * 6) / 5)
    for i, def in ipairs({
        { "matches", L.SUM_CELL_MATCHES }, { "results", L.SUM_CELL_RESULTS }, { "points", L.SUM_CELL_POINTS },
        { "honor", L.SUM_CELL_HONOR }, { "hk", L.SUM_CELL_HK },
    }) do
        local cell = UI.Inset(b)
        cell:SetSize(width, 34)
        cell:SetPoint("TOPLEFT", b, "TOPLEFT", (i - 1) * (width + 6), -16)
        cell.value = UI.Text(cell, "GameFontHighlight", C.WHITE, "CENTER")
        cell.value:SetPoint("TOP", cell, "TOP", 0, -5)
        cell.label = UI.Text(cell, "GameFontDisableSmall", nil, "CENTER")
        cell.label:SetPoint("BOTTOM", cell, "BOTTOM", 0, 5)
        cell.label:SetText(def[2])
        b.cells[def[1]] = cell
    end
    b.last = UI.Cell(b, W, "LEFT")
    b.last:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -55)
    UI.TextColor(b.last, C.SOFT)
    UI.SetTip(b, TodayTip)
    page.today = b
end

local function FillToday(b)
    local today = ns.Stats.Today()
    local kills = ns.Kills.Collect()
    b.cells.matches.value:SetText(FormatNumber(today.matches))
    b.cells.results.value:SetText(today.wins .. " / " .. today.losses)
    b.cells.points.value:SetText(Signed(today.points))
    b.cells.honor.value:SetText(Signed(today.honor))
    b.cells.hk.value:SetText(FormatNumber(kills.today))
    b.last:SetText(LastText())
end

---------------------------------------------------------------------------
-- Status line: only when something is going on
---------------------------------------------------------------------------
-- An invitation, else a match, else the queues, else values hidden by the
-- game (as seen at the last refresh). Returns the left text, the right text
-- and the color, or nil.
local function StatusTexts(page)
    local now = time()
    local queues = ns.Queue.Current()
    for _, q in ipairs(queues) do
        if q.status == "confirm" then
            local left = ns.Queue.SecondsLeft(q.slot)
            return L.TAG_TITLE .. " " .. (q.name or L.UNKNOWN), left and ns.FormatClock(left) or "", C.GREEN
        end
    end
    local match = ns.Matches.Current()
    if match and not match.ended and match.since then
        local name = match.name or (match.key and ns.BG.Name(match.key)) or L.UNKNOWN
        return L.SUM_IN_MATCH:format(name, ns.FormatTime(math.max(now - match.since, 60))), "", C.GREEN
    end
    if #queues == 1 then
        local q = queues[1]
        local waited = ns.FormatClock(math.max(now - (q.since or now), 0))
        local usual = q.key and ns.Stats.QueueTime(q.key, ns.PlayerFaction())
        local right = usual and L.SUM_QUEUE_USUAL:format(waited, ns.FormatShortTime(usual)) or waited
        return L.SUM_QUEUE:format(q.name or L.UNKNOWN), right, C.WHITE
    elseif #queues > 1 then
        local parts = {}
        for _, q in ipairs(queues) do
            parts[#parts + 1] = (q.name or L.UNKNOWN) .. " " .. ns.FormatClock(math.max(now - (q.since or now), 0))
        end
        return L.SUM_QUEUE:format(table.concat(parts, ", ")), "", C.WHITE
    end
    if (page.view and page.view.hidden) or ns.Kills.hidden then
        return L.SUM_HIDDEN, "", C.GREY
    end
    return nil
end

local function BuildStatus(page)
    local bar = UI.Inset(page)
    bar:SetSize(W, 24)
    bar:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 0, 0)
    bar.left = UI.Text(bar, "GameFontHighlightSmall")
    bar.left:SetPoint("LEFT", bar, "LEFT", 8, 0)
    bar.right = UI.Text(bar, "GameFontHighlightSmall", C.SOFT, "RIGHT")
    bar.right:SetPoint("RIGHT", bar, "RIGHT", -8, 0)
    bar:Hide()
    page.status = bar
end

local function FillStatus(page)
    local left, right, color = StatusTexts(page)
    if left then
        UI.Set(page.status.left, left, color)
        page.status.right:SetText(right)
        page.status:Show()
    else
        page.status:Hide()
    end
end

---------------------------------------------------------------------------
-- Welcome, the first time
---------------------------------------------------------------------------
local function WelcomeLines()
    local lines, imported = {}, false
    for _, which in ipairs({ "hkf", "rpf" }) do
        local text, done = ns.Import.StateText(which)
        if done then
            imported = true
            lines[#lines + 1] = text
        end
    end
    if not imported then
        lines[#lines + 1] = L.SUM_IMPORT_NONE
    end
    for _, line in ipairs(ns.Import.PendingLines({})) do
        lines[#lines + 1] = line
    end
    return table.concat(lines, "\n")
end

local function BuildWelcome(page)
    local f = UI.Inset(page)
    f:SetSize(W, RANK_HEIGHT + 58)
    f:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    f.text = UI.Text(f, "GameFontHighlight")
    f.text:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -10)
    f.text:SetWidth(W - 20)
    f.text:SetText(L.SUM_WELCOME)
    f.lines = UI.Text(f, "GameFontHighlightSmall", C.SOFT)
    f.lines:SetPoint("TOPLEFT", f.text, "BOTTOMLEFT", 0, -6)
    f.lines:SetWidth(W - 120)
    f.ok = UI.Button(f, L.SUM_GOT_IT, function()
        ns.db.settings.window.welcomeDismissed = true
        UI.Refresh()
    end)
    f.ok:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 8)
    f:Hide()
    page.welcome = f
end

---------------------------------------------------------------------------
-- The tab
---------------------------------------------------------------------------
local function Build(page)
    BuildRank(page)
    BuildCap(page)
    BuildWelcome(page)
    BuildWhere(page)
    BuildToday(page)
    BuildStatus(page)
end

local function Refresh(page)
    local v = ns.Stats.RankView()
    page.view = v
    local y
    if ns.db.settings.window.welcomeDismissed then
        page.welcome:Hide()
        FillRank(page.rank, v)
        FillCap(page.cap, v)
        page.rank:Show()
        page.cap:ClearAllPoints()
        page.cap:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -(RANK_HEIGHT + 4))
        page.cap:Show()
        y = -(RANK_HEIGHT + 4) - page.cap:GetHeight() - 4
    else
        page.rank:Hide()
        page.cap:Hide()
        page.welcome.lines:SetText(WelcomeLines())
        page.welcome:Show()
        y = -page.welcome:GetHeight() - 6
    end
    y = FillWhere(page, v, y)
    page.today:ClearAllPoints()
    page.today:SetPoint("TOPLEFT", page, "TOPLEFT", 0, y)
    FillToday(page.today)
    FillStatus(page)
end

-- Every second: the status line (times in queue, countdown); every five
-- seconds, the rest ("25 min ago").
local function Tick(page, count)
    if count % 5 == 0 then
        Refresh(page)
    else
        FillStatus(page)
    end
end

UI.RegisterTab({
    id = "summary", order = 1, label = L.TAB_SUMMARY,
    build = Build, refresh = Refresh, tick = Tick,
})
