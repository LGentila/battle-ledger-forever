-- Battle Ledger Forever: the slash commands, /blf and /battleledger.
--
-- /blf alone opens or closes the window; /blf help lists the commands.
-- Battleground names given as arguments are compared without capitals or
-- accents (or given by their number in the list).

local _, ns = ...
local L = ns.L

SLASH_BATTLELEDGERFOREVER1 = "/blf"
SLASH_BATTLELEDGERFOREVER2 = "/battleledger"

local LOG_DEFAULT, LOG_MAX = 10, 50

-- A line of a list, after a first line with the title of the add-on.
local function Line(text)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("  " .. text)
    end
end

local commands = {}

function commands.options()
    ns.UI.OpenOptions()
end

-- Rank, weekly cap, best battleground and the points of each one.
function commands.stats()
    local v = ns.Stats.RankView()
    local s = v.state
    if not (s and s.rank) then
        ns.Print(L.STATS_NO_RANK)
    elseif s.isMax then
        ns.Print(L.STATS_RANK_MAX:format(s.rank))
    elseif s.remaining then
        ns.Print(L.STATS_RANK:format(s.rank, ns.FormatNumber(s.remaining), s.rank + 1))
    end
    local reset = ns.FormatTime(ns.SecondsUntilWeeklyReset())
    if s and not s.isMax and s.weekLeft then
        if s.capped then
            Line(L.STATS_CAPPED:format(reset))
        else
            Line(L.STATS_CAP:format(ns.FormatNumber(s.weekLeft), reset))
        end
    end
    local best = v.best
    if best then
        if v.capped then
            Line(L.STATS_BEST_HONOR:format(ns.UI.BGLabel(best.name, best.isHoliday), ns.FormatNumber(best.hph)))
        else
            Line(L.STATS_BEST:format(ns.UI.BGLabel(best.name, best.isHoliday), ns.FormatNumber(best.pph),
                ns.UI.NeedText(best)))
        end
    end
    for _, row in ipairs(v.rows) do
        Line(L.STATS_ROW:format(ns.UI.BGLabel(row.name, row.isHoliday), ns.FormatNumber(row.win),
            ns.FormatNumber(row.loss)))
    end
    if v.holiday then
        Line(L.CTA_NOW:format(v.holiday.name, ns.BG.SourceText(v.holidaySource)))
    else
        Line(L.CTA_NOW_NONE)
    end
end

-- The last matches of the character, most recent first.
function commands.log(arg)
    local count = tonumber(arg) or LOG_DEFAULT
    count = math.max(1, math.min(math.floor(count), LOG_MAX))
    local list = ns.Matches.Last(ns.charKey, count)
    if #list == 0 then
        ns.Print(L.LOG_EMPTY)
        return
    end
    ns.Print(L.LOG_HEADER)
    for _, m in ipairs(list) do
        Line(ns.FormatDate(m.time) .. " " .. ns.Matches.ReportLine(m))
    end
end

function commands.export()
    ns.Export.Show()
end

function commands.share()
    ns.UI.ShowShare()
end

-- "/blf import" opens the same window, with the box to paste in.
commands.import = function()
    ns.UI.ShowShare(true)
end

-- /blf cta: the Call to Arms now and the list; /blf cta <battleground>,
-- none or auto: set it until the weekly reset.
function commands.cta(arg)
    if arg ~= "" then
        local _, message = ns.BG.ApplyOverride(arg)
        ns.Print(message or L.CTA_ERR)
        return
    end
    local _, all = ns.BG.List()
    local holiday, source = ns.BG.GetHoliday(all)
    if holiday then
        ns.Print(L.CTA_NOW:format(holiday.name, ns.BG.SourceText(source)))
    else
        ns.Print(L.CTA_NOW_NONE)
    end
    local names = {}
    for i, bg in ipairs(all) do
        names[#names + 1] = i .. ". " .. bg.name
    end
    if #names > 0 then
        Line(L.CTA_LIST:format(table.concat(names, ", ")))
    end
    Line(L.CTA_USAGE)
end

function commands.forget(arg)
    if ns.Fold(arg) == "confirm" then
        ns.Stats.Forget()
        ns.Print(L.FORGET_DONE)
    else
        ns.Print(L.FORGET_ASK)
    end
end

function commands.reset()
    ns.UI.ResetPositions()
    ns.Print(L.RESET_DONE)
end

function commands.attach(arg)
    local _, message = ns.UI.SetPvPFrame(arg)
    ns.Print(message)
end

function commands.auto()
    ns.Print(ns.UI.AutoPvPFrame())
end

function commands.check()
    ns.Diagnostics.Show()
end

function commands.help()
    ns.Print(L.HELP_TITLE)
    for _, text in ipairs(L.HELP) do
        Line(text)
    end
end

SlashCmdList.BATTLELEDGERFOREVER = function(msg)
    if not ns.db then
        return
    end
    msg = ns.String(msg) or ""
    local command, rest = msg:match("^%s*(%S*)%s*(.-)%s*$")
    command = (command or ""):lower()
    if command == "" then
        ns.UI.Toggle()
        return
    end
    local fn = commands[command]
    if not fn then
        ns.Print(L.UNKNOWN_COMMAND)
        return
    end
    fn(rest or "")
end
