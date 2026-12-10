-- Battle Ledger Forever: the Characters tab.
--
-- Who can still earn rank points this week: every character of the account,
-- with its faction, level, rank, the points left before the weekly cap and
-- its honorable kills, then the account total (without the ignored ones, as
-- Honorable Kills Forever). The season total, the matches of the week and the
-- last login are in the tooltip. A click on a column sorts; a right click on
-- a row ignores, follows or deletes the character.

local _, ns = ...
local L = ns.L
local UI = ns.UI
local C = ns.COLORS

local FormatNumber = ns.FormatNumber
local W = UI.CONTENT_WIDTH
local ROW = 16
local MAX_ROWS = 16
local BADGE = 14

-- The list keeps 20 pixels on its right for its scroll bar.
local COLUMNS = {
    { key = "name", width = W - 16 - 20 - 30 - 36 - 84 - 56 - 4 * 5, gap = 5 },
    { key = "level", width = 30, justify = "RIGHT", gap = 5 },
    { key = "rank", width = 36, justify = "RIGHT", gap = 5 },
    { key = "cap", width = 84, justify = "RIGHT", gap = 5 },
    { key = "kills", width = 56, justify = "RIGHT", gap = 5 },
}

-- Sorting by a name starts from A, by a number from the highest.
local ASCENDING_FIRST = { name = true }

local function Settings()
    return ns.db.settings.characters
end

local function Number(value)
    if type(value) == "number" then
        return FormatNumber(value)
    end
    return L.DASH
end

local function SetBadge(texture, faction)
    if faction == "Alliance" or faction == "Horde" then
        texture:SetTexture("Interface\\TargetingFrame\\UI-PVP-" .. faction)
        texture:SetTexCoord(0, 0.65625, 0, 0.65625)
        texture:Show()
    else
        texture:Hide()
    end
end

local function Fill(row, r)
    local cells = row.cells
    row.current:SetShown(r.isCurrent and true or false)
    if r.pseudo then
        row.badge:Hide()
        UI.Set(cells.name, r.name, C.GREY)
        for _, key in ipairs({ "level", "rank", "cap", "kills" }) do
            UI.Set(cells[key], L.DASH, C.GREY)
        end
        return
    end
    SetBadge(row.badge, r.faction)
    local name, color = UI.CharacterLabel(r.key)
    if r.ignored then
        UI.Set(cells.name, name .. " (" .. L.CHAR_IGNORED .. ")", C.GREY)
    else
        UI.Set(cells.name, name, color)
    end
    local text = r.ignored and C.GREY or C.WHITE
    UI.Set(cells.level, Number(r.level), text)
    UI.Set(cells.rank, Number(r.rank), text)
    if r.capReached then
        UI.Set(cells.cap, L.CHAR_CAP_REACHED, r.ignored and C.GREY or C.GREEN)
    elseif r.capLeft then
        UI.Set(cells.cap, FormatNumber(r.capLeft), r.notThisWeek and C.GREY or text)
    else
        UI.Set(cells.cap, L.DASH, C.GREY)
    end
    UI.Set(cells.kills, Number(r.kills), text)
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
    if r.level then
        UI.TipLine(L.CHAR_TIP_LEVEL:format(r.level, r.faction or L.UNKNOWN), C.SOFT)
    end
    if r.isCurrent then
        UI.TipLine(L.CHAR_CURRENT, C.GOLD)
    end
    if r.ignored then
        UI.TipLine(L.CHAR_IGNORE_TIP, C.GREY)
    end
    if r.rank then
        UI.TipDouble(L.COL_RANK, L.CHAR_TIP_RANK:format(r.rank, Number(r.total)))
    end
    if r.capReached then
        UI.TipDouble(L.CHAR_TIP_CAP, L.CHAR_CAP_REACHED, C.GOLD, C.GREEN)
    elseif r.capLeft then
        UI.TipDouble(L.CHAR_TIP_CAP, L.TIP_POINTS:format(FormatNumber(r.capLeft)))
    end
    if r.notThisWeek then
        UI.TipLine(L.CHAR_NOT_THIS_WEEK, C.GREY)
    end
    UI.TipDouble(L.CHAR_TIP_WEEK, FormatNumber(r.weekMatches or 0))
    if r.kills then
        UI.TipDouble(L.COL_HK, FormatNumber(r.kills))
    end
    if r.lastSeen then
        UI.TipDouble(L.CHAR_TIP_SEEN, ns.FormatDate(r.lastSeen, L.DATE_DAY_YEAR))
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
        { title = true, text = ns.CharacterName(r.key) },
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
    items[#items + 1] = { text = L.BTN_CANCEL }
    UI.ContextMenu(row, items)
end

local function Build(page)
    local inset = UI.Inset(page)
    inset:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    inset:SetSize(W, 80)
    page.inset = inset

    local labels = {
        name = L.COL_CHAR, level = L.COL_LEVEL, rank = L.COL_RANK, cap = L.CHAR_COL_CAP, kills = L.COL_HK,
    }
    page.labels = labels
    local tips = {}
    for _, column in ipairs(COLUMNS) do
        tips[column.key] = L.CHAR_SORT_TIP
    end
    tips.cap = L.CHAR_CAP_TIP .. "\n" .. L.CHAR_SORT_TIP
    tips.kills = L.CHAR_IGNORE_TIP .. "\n" .. L.CHAR_SORT_TIP
    page.header = UI.Header(inset, COLUMNS, labels, tips, function(key)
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
    -- The header's cells start 4 pixels in: the rows' too.
    page.header:SetPoint("TOPLEFT", inset, "TOPLEFT", 4, -5)

    page.list = UI.List(inset, {
        rows = MAX_ROWS, rowHeight = ROW, width = W - 8,
        create = function(row)
            row.current = row:CreateTexture(nil, "BACKGROUND", nil, 1)
            row.current:SetAllPoints(row)
            UI.SetColor(row.current, C.GOLD, 0.1)
            row.current:Hide()
            UI.Cells(row, COLUMNS)
            -- The faction badge, before the name.
            row.badge = row:CreateTexture(nil, "ARTWORK")
            row.badge:SetSize(BADGE, BADGE)
            row.badge:SetPoint("LEFT", row, "LEFT", 4, 0)
            row.cells.name:SetPoint("LEFT", row, "LEFT", 4 + BADGE + 4, 0)
            row.cells.name:SetWidth(COLUMNS[1].width - BADGE - 4)
        end,
        fill = Fill, tip = Tip, onClick = OnClick,
    })
    page.list:SetPoint("TOPLEFT", inset, "TOPLEFT", 4, -5 - ROW)

    page.divider = inset:CreateTexture(nil, "ARTWORK")
    page.divider:SetHeight(1)
    UI.SetColor(page.divider, C.GOLD, 0.35)
    page.total = CreateFrame("Frame", nil, inset)
    page.total:SetSize(W - 28, ROW)
    UI.Cells(page.total, COLUMNS, "GameFontNormalSmall")
    page.total.cells.name:SetText(L.CHAR_ACCOUNT_TOTAL)
    UI.SetTip(page.total, { L.CHAR_ACCOUNT_TOTAL, L.CHAR_ACCOUNT_TIP })

    page.showIgnored = UI.Check(page, "", function(checked)
        Settings().showIgnored = checked
        UI.Refresh()
    end, L.CHAR_IGNORE_TIP)
    page.legend = UI.Text(page, "GameFontDisableSmall")
    page.legend:SetWidth(W - 4)
    page.legend:SetText(L.CHAR_LEGEND)
end

local function Refresh(page)
    local settings = Settings()
    local rows, ignoredCount = ns.Stats.CharacterRows(settings.showIgnored, settings.sort, settings.desc)
    page.list:SetItems(rows, true)
    page.rows = rows
    local visible = math.max(math.min(#rows, MAX_ROWS), 1)
    page.list:SetHeight(visible * ROW)
    local inset = page.inset
    local y = -5 - ROW - visible * ROW
    page.divider:ClearAllPoints()
    page.divider:SetPoint("TOPLEFT", inset, "TOPLEFT", 8, y - 2)
    page.divider:SetPoint("TOPRIGHT", inset, "TOPRIGHT", -8, y - 2)
    y = y - 5
    page.total:ClearAllPoints()
    page.total:SetPoint("TOPLEFT", inset, "TOPLEFT", 4, y)
    for key, fs in pairs(page.total.cells) do
        if key ~= "name" then
            fs:SetText("")
        end
    end
    UI.Set(page.total.cells.kills, Number(ns.Kills.AccountTotal()), C.WHITE)
    UI.TextColor(page.total.cells.name, C.GOLD)
    y = y - ROW - 5
    inset:SetHeight(-y)

    page.showIgnored:ClearAllPoints()
    page.showIgnored:SetPoint("TOPLEFT", page, "TOPLEFT", 0, y - 4)
    UI.SetCheckLabel(page.showIgnored, L.CHAR_SHOW_IGNORED:format(ignoredCount))
    page.showIgnored:SetChecked(settings.showIgnored and true or false)
    page.legend:ClearAllPoints()
    page.legend:SetPoint("TOPLEFT", page, "TOPLEFT", 2, y - 32)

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
    id = "characters", order = 3, label = L.TAB_CHARACTERS,
    build = Build, refresh = Refresh,
})
