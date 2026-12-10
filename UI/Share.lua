-- Battle Ledger Forever: the share code window.
--
-- Your code, to copy and paste on Discord or a forum (no name inside), and a
-- box where the codes of other players are pasted. Their values are kept
-- apart from your own statistics (Share.lua). Opened by the Statistics tab,
-- the options, /blf share and /blf import.

local _, ns = ...
local L = ns.L
local UI = ns.UI
local C = ns.COLORS

local WIDTH, HEIGHT = 560, 410
local share

local function UpdateCommunity()
    share.community:SetText(L.SHARE_COMMUNITY:format(ns.Share.ContributorCount()))
end

-- A box for a text, in a dark inset. readOnlyText: see UI.ScrollEdit.
local function TextBox(name, top, height, readOnlyText)
    local inset = UI.Inset(share)
    inset:SetPoint("TOPLEFT", share, "TOPLEFT", 10, top)
    inset:SetPoint("TOPRIGHT", share, "TOPRIGHT", -10, top)
    inset:SetHeight(height)
    local scroll, edit = UI.ScrollEdit(inset, name, WIDTH - 64, readOnlyText)
    scroll:SetPoint("TOPLEFT", inset, "TOPLEFT", 8, -6)
    scroll:SetPoint("BOTTOMRIGHT", inset, "BOTTOMRIGHT", -28, 6)
    return inset, scroll, edit
end

local function CreateShare()
    share = UI.Window("BattleLedgerForeverShare", UIParent, WIDTH, HEIGHT, L.SHARE_TITLE)
    share:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    share:SetFrameStrata("DIALOG")
    share:SetClampedToScreen(true)
    UI.Movable(share)
    share:Hide()
    UI.CloseWithEscape("BattleLedgerForeverShare")

    share.yours = UI.Text(share, "GameFontHighlightSmall")
    share.yours:SetPoint("TOPLEFT", share, "TOPLEFT", 14, -32)
    share.yours:SetWidth(WIDTH - 28)
    share.codeBox, share.codeScroll, share.code = TextBox("BattleLedgerForeverShareCode", -50, 80, function()
        return share.codeText
    end)

    share.pasteLabel = UI.Text(share, "GameFontHighlightSmall")
    share.pasteLabel:SetPoint("TOPLEFT", share, "TOPLEFT", 14, -144)
    share.pasteLabel:SetWidth(WIDTH - 28)
    share.pasteLabel:SetText(L.SHARE_PASTE)
    share.pasteBox, share.pasteScroll, share.paste = TextBox("BattleLedgerForeverSharePaste", -162, 110)

    share.result = UI.Text(share, "GameFontHighlightSmall")
    share.result:SetPoint("TOPLEFT", share, "TOPLEFT", 14, -282)
    share.result:SetWidth(WIDTH - 28)
    share.community = UI.Text(share, "GameFontHighlightSmall", C.BLUE)
    share.community:SetPoint("BOTTOMLEFT", share, "BOTTOMLEFT", 14, 40)
    share.community:SetWidth(WIDTH - 28)

    share.import = UI.Button(share, L.SHARE_IMPORT, function()
        local messages = ns.Share.ImportText(share.paste:GetText())
        share.result:SetText(table.concat(messages, "\n"))
        for _, message in ipairs(messages) do
            ns.Print(message)
        end
        share.paste:SetText("")
        share.paste:ClearFocus()
        UpdateCommunity()
        UI.Refresh()
    end, 120)
    share.import:SetPoint("BOTTOMLEFT", share, "BOTTOMLEFT", 12, 10)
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
    share.codeBox:SetShown(code ~= nil)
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
