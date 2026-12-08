-- Battle Ledger Forever: the Characters tab.
--
-- Every character of the account: level, faction, rank, season points,
-- points left before the weekly cap, matches of the week, honorable kills
-- and when it was last seen. A click on a column sorts; a right click on a
-- row ignores, follows or deletes the character.

local _, ns = ...
local L = ns.L
local UI = ns.UI
local C = ns.COLORS

local ROWS = 20
local ROW = 17
local FormatNumber = ns.FormatNumber

local COLUMNS = {
    { key = "name", width = 128 },
    { key = "level", width = 30, justify = "RIGHT" },
    { key = "faction", width = 58 },
    { key = "rank", width = 38, justify = "RIGHT" },
    { key = "total", width = 62, justify = "RIGHT" },
    { key = "cap", width = 90, justify = "RIGHT" },
    { key = "week", width = 54, justify = "RIGHT" },
    { key = "kills", width = 58, justify = "RIGHT" },
    { key = "seen", width = 76, justify = "RIGHT" },
}

-- Sorting by a text starts from A, by a number from the highest.
local ASCENDING_FIRST = { name = true, faction = true }

local function Settings()
    return ns.db.settings.characters
end

local function Number(value)
    if type(value) == "number" then
        return FormatNumber(value)
    end
    return L.DASH
end

local function Fill(row, r)
    local cells = row.cells
    row.current:SetShown(r.isCurrent and true or false)
    if r.pseudo then
        UI.Set(cells.name, r.name, C.GREY)
        for _, key in ipairs({ "level", "faction", "rank", "total", "cap", "kills", "seen" }) do
            UI.Set(cells[key], L.DASH, C.GREY)
        end
        UI.Set(cells.week, Number(r.weekMatches), C.GREY)
        return
    end
    local name, color = UI.CharacterLabel(r.key)
    if r.ignored then
        UI.Set(cells.name, name .. " (" .. L.CHAR_IGNORED .. ")", C.GREY)
    else
        UI.Set(cells.name, name, color)
    end
    local text = r.ignored and C.GREY or C.WHITE
    UI.Set(cells.level, Number(r.level), text)
    UI.Set(cells.faction, r.faction or L.DASH, text)
    UI.Set(cells.rank, Number(r.rank), text)
    UI.Set(cells.total, Number(r.total), text)
    if r.capReached then
        UI.Set(cells.cap, L.CHAR_CAP_REACHED, r.ignored and C.GREY or C.GREEN)
    elseif r.capLeft then
        UI.Set(cells.cap, FormatNumber(r.capLeft), r.notThisWeek and C.GREY or text)
    else
        UI.Set(cells.cap, L.DASH, C.GREY)
    end
    UI.Set(cells.week, Number(r.weekMatches), text)
    UI.Set(cells.kills, Number(r.kills), text)
    UI.Set(cells.seen, r.lastSeen and ns.FormatDate(r.lastSeen) or L.DASH, C.SOFT)
end

local function Tip(_, r)
    if r.pseudo then
        UI.TipTitle(r.name)
        local shared = ns.Import.IsShared(ns.FirstName(r.key))
        UI.TipLine((shared and L.CHAR_RPF_SHARED_TIP or L.CHAR_RPF_TIP):format(r.rpfMatches or 0))
        return
    end
    local name, color = UI.CharacterLabel(r.key)
    GameTooltip:SetText(name, color[1], color[2], color[3])
    if r.isCurrent then
        UI.TipLine(L.CHAR_CURRENT, C.GOLD)
        UI.TipLine(L.CHAR_CURRENT_TIP, C.GREY)
    end
    if r.ignored then
        UI.TipLine(L.CHAR_IGNORED .. ": " .. L.CHAR_IGNORE_TIP, C.GREY)
    end
    if r.level then
        UI.TipLine(L.CHAR_TIP_LEVEL:format(r.level, r.faction or L.UNKNOWN), C.WHITE)
    end
    if r.rank then
        UI.TipLine(L.CHAR_TIP_RANK:format(r.rank, Number(r.total)), C.WHITE)
    end
    if r.capReached then
        UI.TipLine(L.CAP_TITLE, C.GREEN)
    elseif r.capLeft then
        UI.TipLine(L.CHAR_TIP_CAP:format(FormatNumber(r.capLeft)), C.WHITE)
    end
    if r.notThisWeek then
        UI.TipLine(L.CHAR_NOT_THIS_WEEK, C.GREY)
    end
    UI.TipLine(L.CHAR_TIP_WEEK:format(r.weekMatches or 0), C.WHITE)
    if r.kills then
        UI.TipLine(L.CHAR_TIP_KILLS:format(FormatNumber(r.kills)), C.WHITE)
    end
    if r.lastSeen then
        UI.TipLine(L.CHAR_TIP_SEEN:format(ns.FormatDate(r.lastSeen, L.DATE_LONG)), C.SOFT)
    end
    UI.TipLine(L.CHAR_RIGHT_CLICK, C.GREY)
end

local function AskDelete(r)
    local name = ns.CharacterName(r.key)
    UI.Confirm(L.CHAR_DELETE_ASK:format(name), L.BTN_DELETE, function()
        ns.Kills.DeleteCharacter(r.key)
        UI.Refresh()
    end)
end

local function OnClick(row, r, button)
    if button ~= "RightButton" or r.pseudo then
        return
    end
    local items = {
        {
            text = r.ignored and L.CHAR_FOLLOW or L.CHAR_IGNORE,
            func = function()
                ns.Kills.SetIgnored(r.key, not r.ignored)
                UI.Refresh()
            end,
        },
    }
    if not r.isCurrent then
        items[#items + 1] = {
            text = L.CHAR_DELETE,
            func = function()
                AskDelete(r)
            end,
        }
    end
    UI.Menu(row, items)
end

local function Build(page)
    local labels = {
        name = L.COL_NAME, level = L.COL_LEVEL, faction = L.COL_FACTION, rank = L.COL_RANK, total = L.COL_TOTAL,
        cap = L.COL_CAP, week = L.COL_WEEK, kills = L.COL_HK, seen = L.COL_SEEN,
    }
    page.labels = labels
    local tips = {}
    for _, column in ipairs(COLUMNS) do
        tips[column.key] = L.CHAR_SORT_TIP
    end
    tips.cap = L.CHAR_CAP_TIP .. "\n" .. L.CHAR_SORT_TIP
    tips.kills = L.CHAR_IGNORE_TIP .. "\n" .. L.CHAR_SORT_TIP
    page.header = UI.Header(page, COLUMNS, labels, tips, function(key)
        local settings = Settings()
        if settings.sort == key then
            settings.desc = not settings.desc
        else
            settings.sort = key
            settings.desc = not ASCENDING_FIRST[key]
        end
        UI.PlayClick(true)
        UI.Refresh()
    end)
    page.header:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    page.list = UI.List(page, {
        rows = ROWS, rowHeight = ROW, width = UI.CONTENT_WIDTH,
        create = function(row)
            row.current = row:CreateTexture(nil, "BACKGROUND", nil, 1)
            row.current:SetAllPoints(row)
            UI.SetColor(row.current, C.GOLD, 0.1)
            row.current:Hide()
            UI.Cells(row, COLUMNS)
        end,
        fill = Fill, tip = Tip, onClick = OnClick,
    })
    page.list:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -18)

    page.showIgnored = UI.Check(page, "", function(checked)
        Settings().showIgnored = checked
        UI.Refresh()
    end, L.CHAR_IGNORE_TIP)
    page.showIgnored:SetPoint("TOPLEFT", page.list, "BOTTOMLEFT", 0, -6)
    page.count = UI.Text(page, "GameFontHighlightSmall", C.SOFT, "RIGHT")
    page.count:SetPoint("TOPRIGHT", page.list, "BOTTOMRIGHT", -2, -12)
    page.hint = UI.Text(page, "GameFontHighlightSmall", C.GREY, "CENTER")
    page.hint:SetPoint("TOP", page.list, "BOTTOM", 60, -12)
    page.hint:SetText(L.CHAR_RIGHT_CLICK)
end

local function Refresh(page)
    local settings = Settings()
    local rows, ignoredCount = ns.Stats.CharacterRows(settings.showIgnored, settings.sort, settings.desc)
    page.list:SetItems(rows, true)
    page.rows = rows
    UI.SetCheckLabel(page.showIgnored, L.CHAR_SHOW_IGNORED:format(ignoredCount))
    page.showIgnored:SetChecked(settings.showIgnored and true or false)
    local real = 0
    for _, r in ipairs(rows) do
        if not r.pseudo then
            real = real + 1
        end
    end
    page.count:SetText(L.CHAR_COUNT:format(real))
    for key, b in pairs(page.header.buttons) do
        local label = page.labels[key]
        if key == settings.sort then
            b.text:SetText(label .. (settings.desc and " v" or " ^"))
            UI.TextColor(b.text, C.WHITE)
        else
            b.text:SetText(label)
            UI.TextColor(b.text, C.GOLD)
        end
    end
end

UI.RegisterTab({
    id = "characters", order = 6, label = L.TAB_CHARACTERS, tip = L.TAB_CHARACTERS_TIP,
    build = Build, refresh = Refresh,
})
