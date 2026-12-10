-- Battle Ledger Forever: the Statistics tab.
--
-- One row per battleground, plus all of them together: matches, win rate,
-- queue time, duration and honor, for this character or every one, over a
-- period. The queue time is always your faction's: it depends a lot on the
-- faction. The rest is in the tooltip of each row: median queue time, honor
-- of a win and of a loss, kills, streaks, records, the Call to Arms and the
-- values of the community (share codes), which are never mixed with your
-- own statistics. Damage and healing are kept for the export.

local _, ns = ...
local L = ns.L
local UI = ns.UI
local C = ns.COLORS

local FormatNumber = ns.FormatNumber
local W = UI.CONTENT_WIDTH
local ROW = 16
local TABLE_TOP = -34

local COLUMNS = {
    { key = "name", width = W - 16 - 44 - 44 - 50 - 52 - 50 - 5 * 5, gap = 5 },
    { key = "matches", width = 44, justify = "RIGHT", gap = 5 },
    { key = "rate", width = 44, justify = "RIGHT", gap = 5 },
    { key = "tag", width = 50, justify = "RIGHT", gap = 5 },
    { key = "duration", width = 52, justify = "RIGHT", gap = 5 },
    { key = "honor", width = 50, justify = "RIGHT", gap = 5 },
}

local CHAR_OPTIONS = {
    { value = "current", text = L.STAT_CHAR_CURRENT }, { value = "all", text = L.STAT_CHAR_ALL },
}
local PERIOD_OPTIONS = {
    { value = "week", text = L.STAT_PERIOD_WEEK }, { value = "lastweek", text = L.STAT_PERIOD_LASTWEEK },
    { value = "season", text = L.STAT_PERIOD_SEASON }, { value = "all", text = L.STAT_PERIOD_ALL },
}

local function Settings()
    return ns.db.settings.filters.bg
end

local function OptionText(options, value)
    for _, option in ipairs(options) do
        if option.value == value then
            return option.text
        end
    end
    return options[1].text
end

-- The filters of the statistics: the character and the period chosen, the
-- queue times of the faction played. cta: "only" for the Call to Arms.
local function Filters(cta)
    local settings = Settings()
    return {
        char = settings.char, period = settings.period, faction = "all", cta = cta or "all", bg = "all",
        tagFaction = ns.PlayerFaction(),
    }
end

local function Average(value)
    return value and UI.FormatDecimal(value) or L.DASH
end

---------------------------------------------------------------------------
-- Tooltip of a row
---------------------------------------------------------------------------
local function StreakText(count, kind)
    return (kind == "win" and L.STAT_STREAK_WINS or L.STAT_STREAK_LOSSES):format(count)
end

local function CommunityLine(key)
    local Share = ns.Share
    local players = Share.ContributorCount()
    if not key or players == 0 then
        return nil
    end
    local parts = {}
    local win, loss = Share.CommunityValue(key, "points", "win"), Share.CommunityValue(key, "points", "loss")
    if win or loss then
        parts[#parts + 1] = FormatNumber(win) .. " / " .. FormatNumber(loss)
    end
    local tag = Share.CommunityValue(key, "tag", ns.PlayerFaction())
    if tag then
        parts[#parts + 1] = L.STAT_TIP_COMMUNITY_TAG:format(ns.FormatShortTime(tag))
    end
    if #parts == 0 then
        return nil
    end
    return L.STAT_TIP_COMMUNITY:format(table.concat(parts, ", "), players)
end

local function RowTip(row)
    local a, key = row.agg, row.key
    UI.TipTitle(row.label)
    local settings = Settings()
    UI.TipLine(L.STAT_TIP_SCOPE:format(OptionText(PERIOD_OPTIONS, settings.period),
        OptionText(CHAR_OPTIONS, settings.char):lower()), C.SOFT)
    UI.TipDouble(L.STAT_COL_MATCHES, L.STAT_TIP_MATCHES_VALUE:format(FormatNumber(a.matches), a.wins, a.losses))
    if a.matches == 0 and a.tagN == 0 then
        UI.TipLine(L.STAT_EMPTY, C.GREY)
    end
    if a.tagN > 0 then
        UI.TipDouble(L.STAT_TIP_TAG, ns.FormatShortTime(a.tagMean) .. " / " .. ns.FormatShortTime(a.tagMedian))
    end
    if a.duration then
        UI.TipDouble(L.STAT_TIP_DURATION, ns.FormatTime(a.duration))
    end
    if a.honorWin or a.honorLoss then
        UI.TipDouble(L.STAT_TIP_HONOR, FormatNumber(a.honorWin) .. " / " .. FormatNumber(a.honorLoss))
    end
    if a.hk or a.kb or a.deaths then
        UI.TipDouble(L.STAT_TIP_KILLS, Average(a.hk) .. " / " .. Average(a.kb) .. " / " .. Average(a.deaths))
    end
    if a.streak then
        UI.TipDouble(L.STAT_TIP_STREAK, StreakText(a.streak, a.streakType))
    end
    local cta = ns.Stats.BattlegroundStats(Filters("only"))
    local ctaAgg = key and cta.byKey[key] or (not key and cta.total)
    if ctaAgg and ctaAgg.matches > 0 then
        UI.TipDouble(L.STAT_TIP_CTA, L.STAT_TIP_CTA_VALUE:format(FormatNumber(ctaAgg.matches),
            ctaAgg.winRate and ns.FormatPercent(ctaAgg.winRate) or L.DASH))
    end
    local records = a.records
    local lines = {
        { L.STAT_REC_HK, records.hk and FormatNumber(records.hk.value) },
        { L.STAT_REC_KB, records.kb and FormatNumber(records.kb.value) },
        { L.STAT_REC_HONOR, records.honor and FormatNumber(records.honor.value) },
        { L.STAT_REC_FASTEST, records.fastest and ns.FormatTime(records.fastest.value) },
        { L.STAT_REC_LONGEST, records.longest and ns.FormatTime(records.longest.value) },
        { L.STAT_REC_STREAK, a.bestWin > 0 and StreakText(a.bestWin, "win") or nil },
    }
    local first = true
    for _, line in ipairs(lines) do
        if line[2] then
            if first then
                UI.TipGap()
                UI.TipLine(L.STAT_RECORDS, C.GOLD)
                first = false
            end
            UI.TipDouble(line[1], line[2])
        end
    end
    local community = CommunityLine(key)
    if community then
        UI.TipGap()
        UI.TipLine(community, C.BLUE)
    end
end

---------------------------------------------------------------------------
-- The table
---------------------------------------------------------------------------
local function NewRow(page, parent)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(W - 16, ROW)
    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints(row)
    UI.SetColor(highlight, C.WHITE, 0.08)
    UI.Cells(row, COLUMNS, "GameFontHighlightSmall", 0)
    UI.SetTip(row, function(self)
        if self.agg then
            RowTip(self)
        end
    end)
    page.rows[#page.rows + 1] = row
    return row
end

local function FillRow(row, label, agg, key, color)
    row.label, row.agg, row.key = label, agg, key
    local cells = row.cells
    local empty = agg.matches == 0
    UI.Set(cells.name, label, color or (empty and C.GREY or C.WHITE))
    local text = empty and C.GREY or C.WHITE
    UI.Set(cells.matches, FormatNumber(agg.matches), text)
    UI.Set(cells.rate, agg.winRate and ns.FormatPercent(agg.winRate) or L.DASH, text)
    UI.Set(cells.tag, agg.tagMean and ns.FormatShortTime(agg.tagMean) or L.DASH, agg.tagMean and C.WHITE or C.GREY)
    UI.Set(cells.duration, agg.duration and ns.FormatTime(agg.duration) or L.DASH, text)
    UI.Set(cells.honor, agg.honor and FormatNumber(agg.honor) or L.DASH, text)
end

local function Build(page)
    local function Changed(name)
        return function(value)
            Settings()[name] = value
            UI.Refresh()
        end
    end
    page.charLabel = UI.Text(page, "GameFontNormalSmall")
    page.charLabel:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -8)
    page.charLabel:SetText(L.STAT_CHAR)
    page.char = UI.Dropdown(page, 130, CHAR_OPTIONS, function()
        return Settings().char
    end, Changed("char"), "%s")
    page.char:SetPoint("LEFT", page.charLabel, "RIGHT", 8, 0)
    page.periodLabel = UI.Text(page, "GameFontNormalSmall")
    page.periodLabel:SetPoint("LEFT", page.char, "RIGHT", 18, 0)
    page.periodLabel:SetText(L.STAT_PERIOD)
    page.period = UI.Dropdown(page, 130, PERIOD_OPTIONS, function()
        return Settings().period
    end, Changed("period"), "%s")
    page.period:SetPoint("LEFT", page.periodLabel, "RIGHT", 8, 0)

    local inset = UI.Inset(page)
    inset:SetPoint("TOPLEFT", page, "TOPLEFT", 0, TABLE_TOP)
    inset:SetSize(W, 40)
    page.inset = inset
    local header = CreateFrame("Frame", nil, inset)
    header:SetSize(W - 16, ROW)
    header:SetPoint("TOPLEFT", inset, "TOPLEFT", 8, -5)
    UI.Cells(header, COLUMNS, "GameFontNormalSmall", 0)
    local labels = {
        name = L.COL_BG, matches = L.STAT_COL_MATCHES, rate = L.STAT_COL_RATE, tag = L.STAT_COL_TAG,
        duration = L.STAT_COL_DURATION, honor = L.STAT_COL_HONOR,
    }
    for key, fs in pairs(header.cells) do
        UI.Set(fs, labels[key], C.GOLD)
    end
    page.rows = {}
    page.total = NewRow(page, inset)
    page.divider = inset:CreateTexture(nil, "ARTWORK")
    page.divider:SetHeight(1)
    UI.SetColor(page.divider, C.GOLD, 0.35)

    page.empty = UI.Text(page, "GameFontHighlightSmall", C.GREY)
    page.empty:SetText(L.STAT_EMPTY)
    page.hover = UI.Text(page, "GameFontDisableSmall")
    page.hover:SetText(L.STAT_HOVER)

    page.share = UI.Button(page, L.STAT_SHARE, function()
        UI.ShowShare()
    end)
    page.share:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    UI.SetTip(page.share, { L.STAT_SHARE, L.SHARE_BUTTON_TIP })
    page.community = CreateFrame("Frame", nil, page)
    page.community:SetSize(200, 16)
    page.community:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 2, 3)
    page.community.text = UI.Text(page.community, "GameFontHighlightSmall", C.BLUE)
    page.community.text:SetPoint("LEFT", page.community, "LEFT", 0, 0)
    UI.SetTip(page.community, function()
        UI.TipTitle(L.STAT_COMMUNITY:format(ns.Share.ContributorCount()))
        UI.TipLine(L.STAT_COMMUNITY_TIP)
    end)
end

local function Refresh(page)
    page.char:Refresh()
    page.period:Refresh()
    local stats = ns.Stats.BattlegroundStats(Filters())
    local _, all = ns.BG.List()
    local holiday = ns.BG.GetHoliday(all)
    local inset = page.inset
    local y = -5 - ROW
    -- page.rows[1] is the row of every battleground, the others follow.
    for i, key in ipairs(stats.keys) do
        local row = page.rows[i + 1] or NewRow(page, inset)
        local isHoliday = holiday ~= nil and holiday.key == key
        FillRow(row, UI.BGLabel(ns.BG.Name(key), isHoliday), stats.byKey[key], key)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", inset, "TOPLEFT", 8, y)
        row:Show()
        y = y - ROW
    end
    for i = #stats.keys + 2, #page.rows do
        page.rows[i].agg = nil
        page.rows[i]:Hide()
    end
    page.divider:ClearAllPoints()
    page.divider:SetPoint("TOPLEFT", inset, "TOPLEFT", 8, y - 2)
    page.divider:SetPoint("TOPRIGHT", inset, "TOPRIGHT", -8, y - 2)
    y = y - 5
    FillRow(page.total, L.STAT_ALL, stats.total, nil, C.GOLD)
    page.total:ClearAllPoints()
    page.total:SetPoint("TOPLEFT", inset, "TOPLEFT", 8, y)
    y = y - ROW - 5
    inset:SetHeight(-y)

    local below = TABLE_TOP + y - 6
    page.empty:ClearAllPoints()
    page.empty:SetPoint("TOPLEFT", page, "TOPLEFT", 2, below)
    page.empty:SetShown(stats.total.matches == 0)
    page.hover:ClearAllPoints()
    page.hover:SetPoint("TOPLEFT", page, "TOPLEFT", 2, below - (page.empty:IsShown() and 16 or 0))
    local players = ns.Share.ContributorCount()
    page.community.text:SetText(players > 0 and L.STAT_COMMUNITY:format(players) or L.STAT_COMMUNITY_NONE)
    UI.TextColor(page.community.text, players > 0 and C.BLUE or C.GREY)
end

UI.RegisterTab({
    id = "statistics", order = 2, label = L.TAB_STATISTICS,
    build = Build, refresh = Refresh,
})
