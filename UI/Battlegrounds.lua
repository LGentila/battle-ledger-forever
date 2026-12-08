-- Battle Ledger Forever: the Battlegrounds tab and the share code window.
--
-- One column per battleground, plus all of them together: matches, results,
-- queue times, durations, honor, kills, streaks and records, with filters.
-- The values of the community (share codes) are shown apart, never mixed
-- with your own statistics.

local _, ns = ...
local L = ns.L
local UI = ns.UI
local C = ns.COLORS

local LABEL_WIDTH = 150
local ROW = 13
local TOP = -28 -- below the filters
local HEADER = 26
local FormatNumber = ns.FormatNumber

local function Avg(value)
    return value and UI.FormatDecimal(value) or nil
end

-- Rows of the table. kind: "stat" (value of an aggregate), "title",
-- "record" (with the match in its tooltip), "community".
local ROWS = {
    { kind = "stat", label = L.BGS_MATCHES, value = function(a) return FormatNumber(a.matches) end },
    { kind = "stat", label = L.BGS_RESULTS, value = function(a) return a.wins .. " / " .. a.losses end },
    { kind = "stat", label = L.BGS_WINRATE, value = function(a) return a.winRate and ns.FormatPercent(a.winRate) end },
    { kind = "stat", label = L.BGS_TAG, value = function(a) return a.tagMean and ns.FormatShortTime(a.tagMean) end },
    { kind = "stat", label = L.BGS_TAG_MEDIAN,
        value = function(a) return a.tagMedian and ns.FormatShortTime(a.tagMedian) end },
    { kind = "stat", label = L.BGS_DURATION, value = function(a) return a.duration and ns.FormatTime(a.duration) end },
    { kind = "stat", label = L.BGS_HONOR, value = function(a) return a.honor and FormatNumber(a.honor) end },
    { kind = "stat", label = L.BGS_HONOR_WL, value = function(a)
        if a.honorWin or a.honorLoss then
            return FormatNumber(a.honorWin) .. " / " .. FormatNumber(a.honorLoss)
        end
    end },
    { kind = "stat", label = L.BGS_HK, value = function(a) return Avg(a.hk) end },
    { kind = "stat", label = L.BGS_KB, value = function(a) return Avg(a.kb) end },
    { kind = "stat", label = L.BGS_DEATHS, value = function(a) return Avg(a.deaths) end },
    { kind = "stat", label = L.BGS_DAMAGE, value = function(a) return a.damage and FormatNumber(a.damage) end },
    { kind = "stat", label = L.BGS_HEALING, value = function(a) return a.healing and FormatNumber(a.healing) end },
    { kind = "stat", label = L.BGS_STREAK, value = function(a)
        if a.streak then
            return (a.streakType == "win" and L.BGS_STREAK_WINS or L.BGS_STREAK_LOSSES):format(a.streak)
        end
    end },
    { kind = "stat", label = L.BGS_BEST_STREAKS, value = function(a)
        if a.bestWin > 0 or a.bestLoss > 0 then
            return a.bestWin .. " / " .. a.bestLoss
        end
    end },
    { kind = "title", label = L.BGS_RECORDS },
    { kind = "record", label = L.BGS_REC_HK, record = "hk", format = FormatNumber },
    { kind = "record", label = L.BGS_REC_KB, record = "kb", format = FormatNumber },
    { kind = "record", label = L.BGS_REC_HONOR, record = "honor", format = FormatNumber },
    { kind = "record", label = L.BGS_REC_FASTEST, record = "fastest", format = ns.FormatTime },
    { kind = "record", label = L.BGS_REC_LONGEST, record = "longest", format = ns.FormatTime },
    { kind = "title", label = L.BGS_COMMUNITY, community = true },
    { kind = "community", label = L.BGS_COMM_POINTS, field = "points" },
    { kind = "community", label = L.BGS_COMM_POINTS_CTA, field = "pointsCta" },
    { kind = "community", label = L.BGS_COMM_TAG, field = "tag" },
    { kind = "community", label = L.BGS_COMM_DURATION, field = "duration" },
}

local function Filters()
    return ns.db.settings.filters.bg
end

local function CommunityText(key, field)
    local Share = ns.Share
    if field == "points" or field == "pointsCta" then
        local win = Share.CommunityValue(key, field, "win")
        local loss = Share.CommunityValue(key, field, "loss")
        if win or loss then
            return FormatNumber(win) .. " / " .. FormatNumber(loss)
        end
    elseif field == "tag" then
        local value = Share.CommunityValue(key, "tag", ns.PlayerFaction())
        return value and ns.FormatShortTime(value)
    elseif field == "duration" then
        local value = Share.CommunityValue(key, "duration")
        return value and ns.FormatTime(value)
    end
    return nil
end

local function Build(page)
    local options = {
        char = { { value = "current", text = L.F_CURRENT }, { value = "all", text = L.F_ALL } },
        period = {
            { value = "week", text = L.F_WEEK }, { value = "lastweek", text = L.F_LASTWEEK },
            { value = "season", text = L.F_SEASON }, { value = "all", text = L.F_ALLTIME },
        },
        faction = { { value = "current", text = L.F_CURRENT_F }, { value = "all", text = L.F_ALL_F } },
        cta = {
            { value = "all", text = L.F_ALL }, { value = "only", text = L.F_CTA_ONLY },
            { value = "without", text = L.F_CTA_WITHOUT },
        },
    }
    local formats = { char = L.FILTER_CHAR, period = L.FILTER_PERIOD, faction = L.FILTER_FACTION, cta = L.FILTER_CTA }
    page.filters = {}
    local previous
    for _, name in ipairs({ "char", "period", "faction", "cta" }) do
        local b = UI.Cycle(page, formats[name], options[name], function()
            return Filters()[name]
        end, function(value)
            Filters()[name] = value
            UI.Refresh()
        end, name == "faction" and L.FILTER_FACTION_TIP or nil)
        if previous then
            b:SetPoint("LEFT", previous, "RIGHT", 6, 0)
        else
            b:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
        end
        page.filters[name] = b
        previous = b
    end

    page.labels = {}
    for r, def in ipairs(ROWS) do
        local fs = UI.Cell(page, LABEL_WIDTH - 6, "LEFT", def.kind == "title" and "GameFontNormalSmall" or nil)
        fs:SetPoint("TOPLEFT", page, "TOPLEFT", 4, TOP - HEADER - (r - 1) * ROW)
        UI.Set(fs, def.label, def.kind == "title" and C.GOLD or C.SOFT)
        page.labels[r] = fs
    end
    -- The help of the community section.
    local communityRow
    for r, def in ipairs(ROWS) do
        if def.community then
            communityRow = r
        end
    end
    page.communityTip = CreateFrame("Frame", nil, page)
    page.communityTip:SetSize(LABEL_WIDTH, ROW)
    page.communityTip:SetPoint("TOPLEFT", page, "TOPLEFT", 4, TOP - HEADER - (communityRow - 1) * ROW)
    UI.SetTip(page.communityTip, function()
        UI.TipTitle(L.BGS_COMMUNITY)
        UI.TipLine(L.BGS_COMM_TIP:format(ns.Share.ContributorCount()))
    end)
    page.communityNone = UI.Text(page, "GameFontHighlightSmall", C.GREY)
    page.communityNone:SetPoint("TOPLEFT", page, "TOPLEFT", LABEL_WIDTH, TOP - HEADER - communityRow * ROW)
    page.communityNone:SetText(L.BGS_COMM_NONE)
    page.communityRow = communityRow
    page.columns = {}

    page.empty = UI.Text(page, "GameFontHighlightSmall", C.GREY)
    page.empty:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 4, 8)
    page.empty:SetText(L.BGS_EMPTY)
    page.share = UI.Button(page, L.BGS_SHARE, function()
        UI.ShowShare()
    end)
    page.share:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 2)
    UI.SetTip(page.share, { L.OPT_SHARE, L.OPT_SHARE_TIP })
end

-- The cells of a column, created the first time it is needed.
local function Column(page, c)
    local column = page.columns[c]
    if column then
        return column
    end
    column = { cells = {}, buttons = {} }
    column.header = UI.Text(page, "GameFontNormalSmall", nil, "RIGHT")
    if column.header.SetMaxLines then
        column.header:SetMaxLines(2)
    end
    for r, def in ipairs(ROWS) do
        if def.kind ~= "title" then
            local fs = UI.Cell(page, 60, "RIGHT")
            column.cells[r] = fs
            if def.kind == "record" then
                local b = CreateFrame("Button", nil, page)
                b:SetHeight(ROW)
                UI.SetTip(b, function(self)
                    local m = self.match
                    if not m then
                        return
                    end
                    UI.TipTitle(UI.BGLabel(ns.BG.Name(m.key), m.cta))
                    UI.TipLine(L.TIP_RECORD_MATCH:format(ns.FormatDate(m.time, L.DATE_LONG), ns.CharacterName(m.char)))
                end)
                column.buttons[r] = b
            end
        end
    end
    page.columns[c] = column
    return column
end

local function PlaceColumn(page, column, x, width)
    column.header:ClearAllPoints()
    column.header:SetPoint("BOTTOMRIGHT", page, "TOPLEFT", x + width, TOP - HEADER + 2)
    column.header:SetWidth(width - 4)
    for r, fs in pairs(column.cells) do
        local y = TOP - HEADER - (r - 1) * ROW
        fs:SetWidth(width - 4)
        fs:ClearAllPoints()
        fs:SetPoint("TOPRIGHT", page, "TOPLEFT", x + width, y)
        local b = column.buttons[r]
        if b then
            b:SetWidth(width - 4)
            b:ClearAllPoints()
            b:SetPoint("TOPRIGHT", page, "TOPLEFT", x + width, y)
        end
    end
end

local function FillColumn(column, title, agg, key)
    UI.Set(column.header, title, C.GOLD)
    column.header:Show()
    local hasCommunity = ns.Share.ContributorCount() > 0
    for r, def in ipairs(ROWS) do
        local fs = column.cells[r]
        if fs then
            local text
            if def.kind == "stat" then
                text = def.value(agg)
            elseif def.kind == "record" then
                local record = agg.records[def.record]
                text = record and def.format(record.value)
                column.buttons[r].match = record and record.match
                column.buttons[r]:SetShown(record ~= nil)
            elseif def.kind == "community" then
                text = key and hasCommunity and CommunityText(key, def.field) or nil
                if not hasCommunity then
                    text = ""
                end
            end
            UI.Set(fs, text or L.DASH, (def.kind == "community") and C.BLUE or (text and C.WHITE or C.GREY))
            fs:Show()
        end
    end
end

local function HideColumn(column)
    column.header:Hide()
    for _, fs in pairs(column.cells) do
        fs:Hide()
    end
    for _, b in pairs(column.buttons) do
        b:Hide()
    end
end

local function Refresh(page)
    for _, b in pairs(page.filters) do
        b:Refresh()
    end
    local stats = ns.Stats.BattlegroundStats(Filters())
    local _, all = ns.BG.List()
    local holiday = ns.BG.GetHoliday(all)
    local count = #stats.keys + 1
    local width = math.floor((UI.CONTENT_WIDTH - LABEL_WIDTH) / count)
    for c = 1, count do
        local column = Column(page, c)
        local x = LABEL_WIDTH + (c - 1) * width
        PlaceColumn(page, column, x, width)
        if c < count then
            local key = stats.keys[c]
            FillColumn(column, UI.BGLabel(ns.BG.Name(key), holiday and holiday.key == key), stats.byKey[key], key)
        else
            FillColumn(column, L.BGS_ALL, stats.total, nil)
        end
    end
    for c = count + 1, #page.columns do
        HideColumn(page.columns[c])
    end
    page.communityNone:SetShown(ns.Share.ContributorCount() == 0)
    page.empty:SetShown(stats.total.matches == 0)
end

UI.RegisterTab({
    id = "battlegrounds", order = 3, label = L.TAB_BATTLEGROUNDS, tip = L.TAB_BATTLEGROUNDS_TIP,
    build = Build, refresh = Refresh,
})

---------------------------------------------------------------------------
-- Share code window
---------------------------------------------------------------------------
local share

local function UpdateCommunity()
    share.community:SetText(L.SHARE_COMMUNITY:format(ns.Share.ContributorCount()))
end

local function CreateShare()
    share = UI.Panel("BattleLedgerForeverShare", UIParent, 560, 400)
    share:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    share:SetFrameStrata("DIALOG")
    share:SetClampedToScreen(true)
    UI.Movable(share)
    share:Hide()
    UI.CloseWithEscape("BattleLedgerForeverShare")

    local title = UI.Text(share, "GameFontNormal")
    title:SetPoint("TOPLEFT", share, "TOPLEFT", 12, -12)
    title:SetText(L.SHARE_TITLE)
    local close = CreateFrame("Button", nil, share, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", share, "TOPRIGHT", -2, -2)

    share.yours = UI.Text(share, "GameFontHighlightSmall")
    share.yours:SetPoint("TOPLEFT", share, "TOPLEFT", 12, -36)
    share.yours:SetWidth(530)
    share.codeScroll, share.code = UI.ScrollEdit(share, "BattleLedgerForeverShareCode", 500, function()
        return share.codeText
    end)
    share.codeScroll:SetPoint("TOPLEFT", share, "TOPLEFT", 14, -64)
    share.codeScroll:SetPoint("TOPRIGHT", share, "TOPRIGHT", -34, -64)
    share.codeScroll:SetHeight(70)

    share.pasteLabel = UI.Text(share, "GameFontHighlightSmall")
    share.pasteLabel:SetPoint("TOPLEFT", share, "TOPLEFT", 12, -150)
    share.pasteLabel:SetWidth(530)
    share.pasteLabel:SetText(L.SHARE_PASTE)
    share.pasteScroll, share.paste = UI.ScrollEdit(share, "BattleLedgerForeverSharePaste", 500)
    share.pasteScroll:SetPoint("TOPLEFT", share, "TOPLEFT", 14, -170)
    share.pasteScroll:SetPoint("TOPRIGHT", share, "TOPRIGHT", -34, -170)
    share.pasteScroll:SetHeight(90)
    local pasteBackground = share:CreateTexture(nil, "BACKGROUND")
    pasteBackground:SetPoint("TOPLEFT", share.pasteScroll, "TOPLEFT", -4, 4)
    pasteBackground:SetPoint("BOTTOMRIGHT", share.pasteScroll, "BOTTOMRIGHT", 4, -4)
    UI.SetColor(pasteBackground, C.WHITE, 0.06)

    share.result = UI.Text(share, "GameFontHighlightSmall")
    share.result:SetPoint("TOPLEFT", share, "TOPLEFT", 12, -272)
    share.result:SetWidth(530)
    share.community = UI.Text(share, "GameFontHighlightSmall", C.BLUE)
    share.community:SetPoint("BOTTOMLEFT", share, "BOTTOMLEFT", 12, 44)
    share.community:SetWidth(530)

    share.import = UI.Button(share, L.SHARE_IMPORT, function()
        local messages = ns.Share.ImportText(share.paste:GetText())
        share.result:SetText(table.concat(messages, "\n"))
        for _, message in ipairs(messages) do
            ns.Print(message)
        end
        share.paste:SetText("")
        share.paste:ClearFocus()
        UpdateCommunity()
    end, 120)
    share.import:SetPoint("BOTTOMLEFT", share, "BOTTOMLEFT", 12, 12)
    share.close = UI.Button(share, L.SHARE_CLOSE, function()
        share:Hide()
    end, 120)
    share.close:SetPoint("BOTTOMRIGHT", share, "BOTTOMRIGHT", -12, 12)
    UI.share = share
end

-- /blf share opens it with your code selected; /blf import, on the box
-- where codes are pasted.
function UI.ShowShare(focusPaste)
    if not ns.db then
        return
    end
    if not share then
        CreateShare()
    end
    local code = ns.Share.MakeCode()
    share.codeText = code or ""
    share.code:SetText(share.codeText)
    share.codeScroll:SetShown(code ~= nil)
    share.yours:SetText(code and L.SHARE_YOURS or L.SHARE_EMPTY)
    share.result:SetText("")
    UpdateCommunity()
    share:Show()
    if focusPaste or not code then
        share.paste:SetFocus()
    else
        share.code:SetFocus()
        share.code:HighlightText()
    end
    return share
end
