-- Battle Ledger Forever: built-in starting values and default settings.
--
-- The add-on measures everything itself, but it shows useful values from the
-- very first login: these numbers are used as long as there is neither a
-- measure of yours nor a value from the community (share codes). Each one has
-- its source and date. Values in grey in the window come from here.
--
-- Battlegrounds are found here by their instance identifier or by their
-- English and French names. The logic never takes the list of battlegrounds
-- from this file: it reads it from the game.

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
-- screenshot of the user); weeks 2 to 5: ranks 6 to 9, with the totals of
-- this table (measured by Rank Points Forever, rpf2612 below). Data mined
-- from the game said "rank 14 in week 10": one more rank each week fits.
-- Used only for projections: the cap is always read in the game.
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
-- has not published official numbers. The matches of rpf2612 (below) gave
-- the same values, except in Alterac Valley.
D.FORUM_POINTS = {
    normal = { win = 100, loss = 25 },
    cta = { win = 150, loss = 35 },
}

-- Starting values per battleground. source: key of the label shown in
-- tooltips (SEED_<source>); count: number of matches behind the value.
--   rpf2612: medians of the 46 matches measured by Rank Points Forever at one
--            player's, from 15 November to 8 December 2026 (data sent by
--            the user, without any name). Points: the only values seen for
--            each battleground, result and Call to Arms. Instance
--            identifiers: GetInstanceInfo() in the battleground.
local function Measured(value, count)
    return { value = value, source = "rpf2612", count = count }
end

D.BATTLEGROUNDS = {
    {
        names = { "Warsong Gulch", "Goulet des Chanteguerres" },
        instanceID = 489,
        minLevel = 10,
        points = {
            normal = { loss = Measured(25, 1) },
            cta = { win = Measured(150, 7), loss = Measured(35, 5) },
        },
        duration = Measured(792, 13), -- as the game reports it, in seconds
        inBG = Measured(909, 13), -- from entering to the end of the match
        honor = { win = Measured(214, 7), loss = Measured(50, 6) },
    },
    {
        -- "Bassin d'Arathi" in the game, "Bassin Arathi" in some texts.
        names = { "Arathi Basin", "Bassin d'Arathi", "Bassin Arathi" },
        instanceID = 529,
        minLevel = 20,
        points = { normal = { win = Measured(100, 1) } },
        duration = Measured(1372, 1),
        inBG = Measured(1487, 1),
        honor = { win = Measured(523, 1) },
    },
    {
        names = { "Darkspear Islands", "\195\142les des Sombrelances" }, -- Îles des Sombrelances, Forever only
        instanceID = 2997,
        points = { cta = { win = Measured(150, 4), loss = Measured(35, 1) } },
        duration = Measured(1068, 5),
        inBG = Measured(997, 5),
        honor = { win = Measured(930, 4), loss = Measured(284, 1) },
    },
    {
        names = { "Alterac Valley", "Vall\195\169e d'Alterac" },
        instanceID = 30,
        minLevel = 51,
        -- 0 point in each of the 27 matches, won or lost (a bug report of 14
        -- November 2026 said so too): said in the tooltip. Never measured
        -- during its Call to Arms: the forum estimate stays.
        points = { normal = { win = Measured(0, 14), loss = Measured(0, 13) } },
        duration = Measured(847, 27),
        inBG = Measured(967, 27),
        honor = { win = Measured(296, 14), loss = Measured(261, 13) },
        note = "AV_ZERO",
    },
}

-- Cautious values for a battleground without built-in values, so that
-- points per hour can be computed from the start.
D.QUEUE_TIME = 300      -- 5 min in queue (estimate: Rank Points Forever did not measure it)
D.MATCH_DURATION = 1200 -- 20 min of match (estimate)
D.SCOREBOARD_TIME = 45  -- time between the end of the match and leaving
-- Honor: medians of the 46 matches of rpf2612, every battleground together.
D.HONOR = { win = 294, loss = 240 }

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

-- Points for a result: value, source key ("rpf2612", "forum"), number of
-- matches behind the value.
function D.Points(key, name, result, cta)
    local bg = D.FindBattleground(key, name)
    local slot = bg and bg.points and bg.points[cta and "cta" or "normal"]
    local seed = slot and slot[result]
    if seed then
        return seed.value, seed.source, seed.count or 0
    end
    return D.FORUM_POINTS[cta and "cta" or "normal"][result], "forum", 0
end

-- A built-in value of a battleground ("duration", "inBG", or "honor" with a
-- result): value, source key, number of matches; nil when there is none.
function D.Value(key, name, field, result)
    local bg = D.FindBattleground(key, name)
    local seed = bg and bg[field]
    if seed and result then
        seed = seed[result]
    end
    if type(seed) == "table" then
        return seed.value, seed.source, seed.count or 0
    end
    return nil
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
