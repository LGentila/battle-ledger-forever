-- Battle Ledger Forever: the Kills tab.
--
-- Honorable kills of the character and of the account, and a chart of the
-- kills day by day over 7, 30 or 90 days, drawn with textures. Each bar is
-- split between battlegrounds (the kills of the matches recorded that day)
-- and the open world (the rest).

local _, ns = ...
local L = ns.L
local UI = ns.UI
local C = ns.COLORS

local CHART_LEFT, CHART_TOP = 34, -84
local CHART_WIDTH = UI.CONTENT_WIDTH - CHART_LEFT - 6
local CHART_HEIGHT = 190
local DAY_CHOICES = { 7, 30, 90 }
local FormatNumber = ns.FormatNumber

local function Settings()
    return ns.db.settings.kills
end

local function Build(page)
    -- Counts of the character, and the account.
    page.stats = {}
    local labels = {
        { L.KILLS_TOTAL }, { L.KILLS_TODAY }, { L.KILLS_YESTERDAY },
        { L.KILLS_THIS_WEEK }, { L.KILLS_LAST_WEEK }, { L.KILLS_ACCOUNT, L.KILLS_ACCOUNT_TIP },
    }
    local cellWidth = math.floor(UI.CONTENT_WIDTH / 3)
    for i, pair in ipairs(labels) do
        local cell = CreateFrame("Frame", nil, page)
        cell:SetSize(cellWidth - 10, 16)
        cell:SetPoint("TOPLEFT", page, "TOPLEFT", ((i - 1) % 3) * cellWidth + 4, -math.floor((i - 1) / 3) * 18)
        cell.label = UI.Cell(cell, cellWidth - 90, "LEFT", "GameFontHighlight")
        cell.label:SetPoint("LEFT", cell, "LEFT", 0, 0)
        UI.Set(cell.label, pair[1], C.SOFT)
        cell.value = UI.Cell(cell, 76, "RIGHT", "GameFontHighlight")
        cell.value:SetPoint("RIGHT", cell, "RIGHT", 0, 0)
        if pair[2] then
            UI.SetTip(cell, { pair[1], pair[2] })
        end
        page.stats[i] = cell
    end

    -- Choices: days and scope.
    page.dayButtons = {}
    local previous
    for _, days in ipairs(DAY_CHOICES) do
        local b = UI.TabButton(page, L.KILLS_DAYS:format(days), function()
            UI.PlayClick(true)
            Settings().days = days
            UI.Refresh()
        end)
        if previous then
            b:SetPoint("LEFT", previous, "RIGHT", 4, 0)
        else
            b:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -46)
        end
        b.days = days
        page.dayButtons[#page.dayButtons + 1] = b
        previous = b
    end
    page.scopeButtons = {}
    for i, scope in ipairs({ "char", "account" }) do
        local b = UI.TabButton(page, scope == "char" and L.KILLS_SCOPE_CHAR or L.KILLS_SCOPE_ACCOUNT, function()
            UI.PlayClick(true)
            Settings().scope = scope
            UI.Refresh()
        end)
        b:SetPoint("LEFT", previous, "RIGHT", i == 1 and 20 or 4, 0)
        if scope == "account" then
            UI.SetTip(b, { L.KILLS_SCOPE_ACCOUNT, L.KILLS_ACCOUNT_TIP })
        end
        b.scope = scope
        page.scopeButtons[#page.scopeButtons + 1] = b
        previous = b
    end

    -- Legend, with the limit of the split.
    local legend = CreateFrame("Frame", nil, page)
    legend:SetSize(260, 16)
    legend:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, -49)
    local function Key(color, text, anchor)
        local swatch = legend:CreateTexture(nil, "ARTWORK")
        swatch:SetSize(10, 10)
        UI.SetColor(swatch, color)
        local fs = UI.Text(legend, "GameFontHighlightSmall", C.SOFT)
        fs:SetText(text)
        if anchor then
            swatch:SetPoint("RIGHT", anchor, "LEFT", -12, 0)
        else
            swatch:SetPoint("RIGHT", legend, "RIGHT", -2 - math.ceil(fs:GetStringWidth()) - 4, 0)
        end
        fs:SetPoint("LEFT", swatch, "RIGHT", 4, 0)
        return swatch
    end
    local world = Key(C.WORLD_PART, L.KILLS_LEGEND_WORLD)
    Key(C.BG_PART, L.KILLS_LEGEND_BG, world)
    UI.SetTip(legend, { L.KILLS_LEGEND_BG .. " / " .. L.KILLS_LEGEND_WORLD, L.KILLS_SPLIT_TIP })
    page.legend = legend

    -- Chart: one bar per day, the bars made the first time they are needed.
    local chart = CreateFrame("Frame", nil, page)
    chart:SetSize(CHART_WIDTH, CHART_HEIGHT)
    chart:SetPoint("TOPLEFT", page, "TOPLEFT", CHART_LEFT, CHART_TOP)
    local back = chart:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(chart)
    UI.SetColor(back, C.WHITE, 0.03)
    local base = chart:CreateTexture(nil, "ARTWORK")
    base:SetHeight(1)
    base:SetPoint("BOTTOMLEFT", chart, "BOTTOMLEFT", 0, 0)
    base:SetPoint("BOTTOMRIGHT", chart, "BOTTOMRIGHT", 0, 0)
    UI.SetColor(base, C.GREY, 0.8)
    page.maxLabel = UI.Text(page, "GameFontHighlightSmall", C.SOFT, "RIGHT")
    page.maxLabel:SetPoint("TOPRIGHT", chart, "TOPLEFT", -4, 0)
    page.zeroLabel = UI.Text(page, "GameFontHighlightSmall", C.SOFT, "RIGHT")
    page.zeroLabel:SetPoint("BOTTOMRIGHT", chart, "BOTTOMLEFT", -4, 0)
    page.zeroLabel:SetText("0")
    page.firstDay = UI.Text(page, "GameFontHighlightSmall", C.SOFT)
    page.firstDay:SetPoint("TOPLEFT", chart, "BOTTOMLEFT", 0, -3)
    page.middleDay = UI.Text(page, "GameFontHighlightSmall", C.SOFT, "CENTER")
    page.middleDay:SetPoint("TOP", chart, "BOTTOM", 0, -3)
    page.lastDay = UI.Text(page, "GameFontHighlightSmall", C.SOFT, "RIGHT")
    page.lastDay:SetPoint("TOPRIGHT", chart, "BOTTOMRIGHT", 0, -3)
    page.chart = chart
    page.bars = {}

    page.noDay = UI.Text(page, "GameFontHighlight", C.GREY, "CENTER")
    page.noDay:SetPoint("CENTER", chart, "CENTER", 0, 0)
    page.noDay:SetText(L.KILLS_NO_DAY)

    -- Summary of the period.
    page.lines = {}
    for i = 1, 4 do
        local fs = UI.Text(page, "GameFontHighlightSmall")
        fs:SetPoint("TOPLEFT", page, "TOPLEFT", 4, CHART_TOP - CHART_HEIGHT - 22 - (i - 1) * 15)
        fs:SetWidth(UI.CONTENT_WIDTH - 8)
        page.lines[i] = fs
    end
end

local function Bar(page, i)
    local bar = page.bars[i]
    if bar then
        return bar
    end
    bar = CreateFrame("Frame", nil, page.chart)
    bar:EnableMouse(true)
    bar.bgPart = bar:CreateTexture(nil, "ARTWORK")
    bar.bgPart:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
    bar.bgPart:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
    UI.SetColor(bar.bgPart, C.BG_PART, 0.9)
    bar.worldPart = bar:CreateTexture(nil, "ARTWORK")
    bar.worldPart:SetPoint("BOTTOMLEFT", bar.bgPart, "TOPLEFT", 0, 0)
    bar.worldPart:SetPoint("BOTTOMRIGHT", bar.bgPart, "TOPRIGHT", 0, 0)
    UI.SetColor(bar.worldPart, C.WORLD_PART, 0.9)
    local highlight = bar:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints(bar)
    UI.SetColor(highlight, C.WHITE, 0.1)
    UI.SetTip(bar, function(self)
        local item = self.item
        if not item then
            return
        end
        UI.TipTitle(UI.DayText(item.day))
        UI.TipLine(L.KILLS_BAR_TIP:format(FormatNumber(item.total), FormatNumber(item.bg), FormatNumber(item.world)),
            C.WHITE)
    end)
    page.bars[i] = bar
    return bar
end

-- Sets a part of a bar; a part of 0 is hidden (a height of 0 is not one).
local function SetPart(texture, height)
    if height <= 0 then
        texture:SetHeight(0.001)
        texture:Hide()
    else
        texture:SetHeight(height)
        texture:Show()
    end
end

local function Refresh(page)
    local settings = Settings()
    local days, scope = settings.days, settings.scope
    if days ~= 7 and days ~= 30 and days ~= 90 then
        days = 30
    end
    for _, b in ipairs(page.dayButtons) do
        b:SetSelected(b.days == days)
    end
    for _, b in ipairs(page.scopeButtons) do
        b:SetSelected(b.scope == scope)
    end

    local kills = ns.Kills.Collect()
    local values = { kills.lifetime, kills.today, kills.yesterday, kills.thisWeek, kills.lastWeek, kills.account }
    for i, cell in ipairs(page.stats) do
        UI.Set(cell.value, FormatNumber(values[i]), C.WHITE)
    end

    local series = ns.Kills.Series(scope, days)
    local summary = ns.Kills.Summary(series)
    local maxValue = 1
    for _, item in ipairs(series) do
        maxValue = math.max(maxValue, item.total)
    end
    local slot = CHART_WIDTH / days
    local gap = days <= 30 and 2 or 1
    local width = math.max(1, math.floor(slot) - gap)
    for i, item in ipairs(series) do
        local bar = Bar(page, i)
        bar.item = item
        bar:ClearAllPoints()
        bar:SetPoint("BOTTOMLEFT", page.chart, "BOTTOMLEFT", math.floor((i - 1) * slot), 0)
        bar:SetSize(width, CHART_HEIGHT)
        bar.bgHeight = CHART_HEIGHT * item.bg / maxValue
        bar.worldHeight = CHART_HEIGHT * item.world / maxValue
        SetPart(bar.bgPart, bar.bgHeight)
        SetPart(bar.worldPart, bar.worldHeight)
        if bar.bgHeight <= 0 then
            -- The world part starts at the bottom when there is no battleground part.
            bar.worldPart:ClearAllPoints()
            bar.worldPart:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
            bar.worldPart:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
        else
            bar.worldPart:ClearAllPoints()
            bar.worldPart:SetPoint("BOTTOMLEFT", bar.bgPart, "TOPLEFT", 0, 0)
            bar.worldPart:SetPoint("BOTTOMRIGHT", bar.bgPart, "TOPRIGHT", 0, 0)
        end
        bar:Show()
    end
    for i = #series + 1, #page.bars do
        page.bars[i].item = nil
        page.bars[i]:Hide()
    end
    page.maxLabel:SetText(FormatNumber(maxValue))
    page.firstDay:SetText(series[1] and UI.DayText(series[1].day) or "")
    page.middleDay:SetText(series[math.floor(#series / 2) + 1] and UI.DayText(series[math.floor(#series / 2) + 1].day)
        or "")
    page.lastDay:SetText(series[#series] and UI.DayText(series[#series].day) or "")

    local bestDay, bestCount = ns.Kills.BestDayEver(scope)
    page.noDay:SetShown(summary.played == 0 and not bestDay)
    local lines = {
        L.KILLS_PERIOD:format(days, FormatNumber(summary.total), FormatNumber(summary.bg), FormatNumber(summary.world)),
    }
    if summary.best then
        lines[#lines + 1] = L.KILLS_BEST:format(UI.DayText(summary.best.day), FormatNumber(summary.best.total))
    end
    if summary.average then
        lines[#lines + 1] = L.KILLS_AVERAGE:format(UI.FormatDecimal(summary.average))
    end
    if bestDay then
        lines[#lines + 1] = L.KILLS_BEST_EVER:format(UI.DayText(bestDay), FormatNumber(bestCount))
    end
    for i, fs in ipairs(page.lines) do
        fs:SetText(lines[i] or "")
    end
    page.series = series
end

UI.RegisterTab({
    id = "kills", order = 5, label = L.TAB_KILLS, tip = L.TAB_KILLS_TIP,
    build = Build, refresh = Refresh,
})
