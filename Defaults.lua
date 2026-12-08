-- Battle Ledger Forever: built-in starting values and default settings.
--
-- The add-on measures everything itself, but it shows useful values from the
-- very first login: these numbers are used as long as there is neither a
-- measure of yours nor a value from the community (share codes). Each one has
-- its source and date. Values in grey in the window come from here.
--
-- Battlegrounds are found here by their English and French names, because
-- their instance identifiers are not all known yet. The logic never takes the
-- list of battlegrounds from this file: it reads it from the game.

local _, ns = ...

local D = {}
ns.D = D

---------------------------------------------------------------------------
-- Rank table
---------------------------------------------------------------------------
-- Points each rank costs, read in the game by Rank Points Forever in
-- November 2026: 750, then 150 more each rank up to 2,100 at rank 10, then
-- 2,350, 2,500, 2,650 and 3,000. Only used if the game does not answer
-- (C_MajorFactions.GetTotalReputationForRenownLevel).
D.RANK_COSTS = { 750, 900, 1050, 1200, 1350, 1500, 1650, 1800, 1950, 2100, 2350, 2500, 2650, 3000 }
D.MAX_RANK = 14

function D.TotalForRank(rank)
    local total = 0
    for i = 1, math.min(rank or 0, #D.RANK_COSTS) do
        total = total + D.RANK_COSTS[i]
    end
    return total
end

-- Weekly cap (a rank) by week of the season. Week 1: rank 5 (deduced from a
-- screenshot of the user), week 2: rank 6 (measured). Data mined from the
-- game said "rank 14 in week 10": one more rank each week from rank 5 fits.
-- A hypothesis, used only for projections: the cap is always read in the game.
function D.WeeklyCapRank(week)
    week = tonumber(week)
    if not week or week < 1 then
        return nil
    end
    return math.min(4 + week, D.MAX_RANK)
end

---------------------------------------------------------------------------
-- Rank points per match
---------------------------------------------------------------------------
-- Forum estimates (Blizzard forums, Warsong Gulch, November 2026). Blizzard
-- has not published official numbers.
D.FORUM_POINTS = {
    normal = { win = 100, loss = 25 },
    cta = { win = 150, loss = 35 },
}

-- Starting values per battleground, when something better than the forum
-- estimate is known. source: key of the label shown in tooltips.
--   rpf2611: measured by Rank Points Forever at the user's, November 2026:
--            win at Warsong Gulch during the Call to Arms, 1,740 -> 1,890.
D.BATTLEGROUNDS = {
    {
        names = { "Warsong Gulch", "Goulet des Chanteguerres" },
        instanceID = nil, -- not verified on Forever: /blf check shows it
        minLevel = 10,
        points = { cta = { win = { value = 150, source = "rpf2611" } } },
    },
    {
        names = { "Arathi Basin", "Bassin Arathi" },
        instanceID = nil,
        minLevel = 20,
    },
    {
        names = { "Darkspear Islands", "\195\142les des Sombrelances" }, -- Îles des Sombrelances, Forever only
        instanceID = nil,
    },
    {
        names = { "Alterac Valley", "Vall\195\169e d'Alterac" },
        instanceID = nil,
        minLevel = 51,
        -- A bug report of 14 November 2026 said Alterac Valley gave 0 point:
        -- shown in the tooltip, the forum estimate is kept until measured.
        note = "AV_ZERO",
    },
}

-- Cautious values so that points per hour can be computed from the start.
D.QUEUE_TIME = 300      -- 5 min in queue (estimate)
D.MATCH_DURATION = 1200 -- 20 min of match (estimate)
D.SCOREBOARD_TIME = 45  -- time between the end of the match and leaving
D.HONOR = { win = 240, loss = 160 } -- one match measured by RPF: 244 honor

---------------------------------------------------------------------------
-- Lookups
---------------------------------------------------------------------------
-- The starting values of a battleground, found by any of its names, or by
-- its instance identifier if it is known.
function D.FindBattleground(key, name)
    local folded = name and ns.Fold and ns.Fold(name)
    for _, bg in ipairs(D.BATTLEGROUNDS) do
        if key and bg.instanceID and tostring(bg.instanceID) == key then
            return bg
        end
        if folded then
            for _, n in ipairs(bg.names) do
                if ns.Fold(n) == folded then
                    return bg
                end
            end
        end
    end
    return nil
end

-- Points for a result: value, source key ("rpf2611", "forum").
function D.Points(key, name, result, cta)
    local bg = D.FindBattleground(key, name)
    local slot = bg and bg.points and bg.points[cta and "cta" or "normal"]
    local seed = slot and slot[result]
    if seed then
        return seed.value, seed.source
    end
    return D.FORUM_POINTS[cta and "cta" or "normal"][result], "forum"
end

---------------------------------------------------------------------------
-- Default settings (for the whole account)
---------------------------------------------------------------------------
D.SETTINGS = {
    minimap = { shown = true, angle = 200 },
    pvpButton = { shown = true },
    window = { tab = "overview", welcomeDismissed = false },
    counter = {
        shown = false,
        locked = false,
        rows = {
            hkTotal = true, hkToday = true, hkYesterday = false, hkAccount = false,
            rankLeft = true, capLeft = true, session = false, queue = true,
        },
    },
    alerts = {
        tagSound = true, tagSoundChoice = 1, tagSecondSound = true, tagFlash = true, tagCountdown = true,
        cap = true, matchLine = true,
    },
    data = { useCommunity = true },
    export = { names = false },
    filters = {
        bg = { char = "current", period = "season", faction = "current", cta = "all" },
        history = { char = "all", period = "all", faction = "all", cta = "all", bg = "all" },
    },
    kills = { days = 30, scope = "char" },
    characters = { sort = "rank", desc = true, showIgnored = false },
}
