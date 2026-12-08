-- Battle Ledger Forever: the History tab.
--
-- Every match, most recent first, in a list that reuses a fixed number of
-- rows (smooth with 5,000 matches). The tooltip of a row has everything
-- else; a right click deletes the match, after a confirmation.

local _, ns = ...
local L = ns.L
local UI = ns.UI
local C = ns.COLORS

local ROWS = 20
local ROW = 17
local FormatNumber = ns.FormatNumber

local COLUMNS = {
    { key = "date", width = 66 },
    { key = "char", width = 98 },
    { key = "bg", width = 104 },
    { key = "result", width = 55 },
    { key = "duration", width = 48, justify = "RIGHT" },
    { key = "queue", width = 42, justify = "RIGHT" },
    { key = "points", width = 48, justify = "RIGHT" },
    { key = "honor", width = 44, justify = "RIGHT" },
    { key = "hk", width = 32, justify = "RIGHT" },
    { key = "kb", width = 28, justify = "RIGHT" },
    { key = "deaths", width = 36, justify = "RIGHT" },
}

local RESULT_SHORT = { win = "RES_WIN", loss = "RES_LOSS", draw = "RES_DRAW", left = "RES_LEFT" }

local function Filters()
    return ns.db.settings.filters.history
end

local function Number(value)
    if type(value) == "number" then
        return FormatNumber(value)
    end
    return L.DASH
end

local function Fill(row, m)
    local cells = row.cells
    UI.Set(cells.date, ns.FormatDate(m.time), C.SOFT)
    local name, color = UI.CharacterLabel(m.char)
    UI.Set(cells.char, name, color)
    UI.Set(cells.bg, UI.BGLabel(ns.BG.Name(m.key), m.cta), C.WHITE)
    UI.Set(cells.result, L[RESULT_SHORT[m.result] or "RES_UNKNOWN"], ns.Matches.ResultColor(m.result))
    UI.Set(cells.duration, m.duration and ns.FormatTime(m.duration) or L.DASH, C.WHITE)
    UI.Set(cells.queue, m.queueTime and ns.FormatShortTime(m.queueTime) or L.DASH, C.WHITE)
    if m.seasonReset or type(m.gain) ~= "number" then
        UI.Set(cells.points, L.DASH, C.GREY)
    elseif m.capped then
        UI.Set(cells.points, FormatNumber(m.gain) .. "*", C.ORANGE)
    else
        UI.Set(cells.points, FormatNumber(m.gain), C.WHITE)
    end
    UI.Set(cells.honor, Number(m.honor), C.WHITE)
    UI.Set(cells.hk, Number(m.hk or m.hkScore), C.WHITE)
    UI.Set(cells.kb, Number(m.kb), C.WHITE)
    UI.Set(cells.deaths, Number(m.deaths), C.WHITE)
end

-- Everything that is not in the row.
local function Tip(_, m)
    UI.TipTitle(UI.BGLabel(ns.BG.Name(m.key), m.cta) .. ", " .. ns.Matches.ResultText(m.result))
    UI.TipLine(ns.FormatDate(m.time, L.DATE_LONG) .. ", " .. ns.CharacterName(m.char), C.WHITE)
    if m.level then
        UI.TipLine(L.HIST_LEVEL:format(m.level, m.faction or L.UNKNOWN))
    end
    if m.rankBefore and m.rankAfter then
        UI.TipLine(L.HIST_RANK:format(m.rankBefore, m.rankAfter))
    end
    if m.before and m.after then
        UI.TipLine(L.HIST_TOTAL:format(FormatNumber(m.before), FormatNumber(m.after)))
    end
    if m.creditDelay then
        UI.TipLine(L.HIST_CREDIT:format(ns.FormatShortTime(m.creditDelay)))
    end
    if m.capped then
        UI.TipLine(L.HIST_CAPPED_TIP, C.ORANGE)
    end
    if m.seasonReset then
        UI.TipLine(L.HIST_SEASON_RESET, C.ORANGE)
    end
    if m.queueTime then
        UI.TipLine(L.HIST_QUEUE:format(ns.FormatShortTime(m.queueTime),
            m.queueSrc == "game" and L.HIST_QUEUE_GAME or L.HIST_QUEUE_ADDON))
    end
    if m.queueEst then
        UI.TipLine(L.HIST_QUEUE_EST:format(ns.FormatShortTime(m.queueEst)))
    end
    if type(m.queues) == "number" and m.queues > 1 then
        UI.TipLine(L.HIST_QUEUES:format(m.queues))
    end
    if type(m.group) == "number" then
        UI.TipLine(m.group > 1 and L.HIST_GROUP:format(m.group) or L.HIST_SOLO)
    end
    if m.requested then
        UI.TipLine(L.HIST_REQUESTED:format(ns.BG.Name(m.requested)))
    end
    if m.cta then
        UI.TipLine(L.HIST_CTA_SOURCE:format(m.ctaBG or ns.BG.Name(m.key), ns.BG.SourceText(m.ctaSource)), C.GOLD)
    end
    if m.damage or m.healing then
        UI.TipLine(L.HIST_DAMAGE:format(FormatNumber(m.damage), FormatNumber(m.healing)))
    end
    if m.hkScore then
        UI.TipLine(L.HIST_HKSCORE:format(FormatNumber(m.hkScore)))
    end
    if m.start then
        UI.TipLine(L.HIST_TIMES:format(ns.FormatDate(m.start, "%H:%M"), ns.FormatDate(m.left or m.time, "%H:%M")))
    end
    if m.build or m.version then
        UI.TipLine(L.HIST_VERSION:format(m.build or L.UNKNOWN, m.version or L.UNKNOWN), C.GREY)
    end
    if m.imported then
        UI.TipLine(L.HIST_IMPORTED, C.GREY)
    end
    UI.TipLine(L.HIST_RIGHT_CLICK, C.GREY)
end

local function OnClick(_, m, button)
    if button ~= "RightButton" then
        return
    end
    local summary = ns.FormatDate(m.time) .. ", " .. ns.BG.Name(m.key) .. ", " .. ns.Matches.ResultText(m.result)
    UI.Confirm(L.HIST_DELETE_ASK:format(summary), L.BTN_DELETE, function()
        ns.Matches.Delete(m)
        UI.Refresh()
    end)
end

local function BattlegroundOptions()
    local options = { { value = "all", text = L.BGS_ALL } }
    local _, all = ns.BG.List()
    for _, bg in ipairs(all) do
        options[#options + 1] = { value = bg.key, text = bg.name }
    end
    return options
end

local function Build(page)
    local options = {
        char = { { value = "all", text = L.F_ALL }, { value = "current", text = L.F_CURRENT } },
        period = {
            { value = "all", text = L.F_ALLTIME }, { value = "week", text = L.F_WEEK },
            { value = "lastweek", text = L.F_LASTWEEK }, { value = "season", text = L.F_SEASON },
        },
        faction = { { value = "all", text = L.F_ALL_F }, { value = "current", text = L.F_CURRENT_F } },
        cta = {
            { value = "all", text = L.F_ALL }, { value = "only", text = L.F_CTA_ONLY },
            { value = "without", text = L.F_CTA_WITHOUT },
        },
        bg = BattlegroundOptions,
    }
    local formats = {
        char = L.FILTER_CHAR, period = L.FILTER_PERIOD, faction = L.FILTER_FACTION, cta = L.FILTER_CTA,
        bg = L.FILTER_BG,
    }
    page.filters = {}
    local lines = { { "char", "period", "faction" }, { "cta", "bg" } }
    for l, names in ipairs(lines) do
        local previous
        for _, name in ipairs(names) do
            local b = UI.Cycle(page, formats[name], options[name], function()
                return Filters()[name]
            end, function(value)
                Filters()[name] = value
                UI.Refresh()
            end, name == "faction" and L.FILTER_FACTION_TIP or nil)
            if previous then
                b:SetPoint("LEFT", previous, "RIGHT", 6, 0)
            else
                b:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -(l - 1) * 24)
            end
            page.filters[name] = b
            previous = b
        end
    end
    page.export = UI.Button(page, L.BTN_EXPORT, function()
        ns.Export.Show()
    end)
    page.export:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, 0)
    UI.SetTip(page.export, { L.BTN_EXPORT, L.BTN_EXPORT_TIP })
    page.count = UI.Text(page, "GameFontHighlightSmall", C.SOFT, "RIGHT")
    page.count:SetPoint("TOPRIGHT", page, "TOPRIGHT", -2, -28)

    local labels = {
        date = L.COL_DATE, char = L.COL_CHAR, bg = L.COL_BG, result = L.COL_RESULT, duration = L.COL_DURATION,
        queue = L.COL_QUEUE, points = L.COL_POINTS, honor = L.COL_HONOR, hk = L.COL_HK, kb = L.COL_KB,
        deaths = L.COL_DEATHS,
    }
    page.header = UI.Header(page, COLUMNS, labels, { points = L.HIST_CAPPED_TIP })
    page.header:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -50)
    page.list = UI.List(page, {
        rows = ROWS, rowHeight = ROW, width = UI.CONTENT_WIDTH,
        create = function(row)
            UI.Cells(row, COLUMNS)
        end,
        fill = Fill, tip = Tip, onClick = OnClick,
    })
    page.list:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -68)
    page.empty = UI.Text(page, "GameFontHighlight", C.GREY, "CENTER")
    page.empty:SetPoint("TOP", page.list, "TOP", 0, -40)
    page.empty:SetText(L.HIST_EMPTY)
end

local function Refresh(page)
    for _, b in pairs(page.filters) do
        b:Refresh()
    end
    local filters = Filters()
    local list = ns.Stats.History(filters)
    -- A refresh keeps the place in the list; new filters start at the top.
    local signature = table.concat({ filters.char, filters.period, filters.faction, filters.cta, filters.bg }, "|")
    page.list:SetItems(list, page.signature == signature)
    page.signature = signature
    page.count:SetText(L.HIST_COUNT:format(#list))
    page.empty:SetShown(#list == 0)
end

UI.RegisterTab({
    id = "history", order = 4, label = L.TAB_HISTORY, tip = L.TAB_HISTORY_TIP,
    build = Build, refresh = Refresh,
})
