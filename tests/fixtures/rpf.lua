-- Saved variables of Rank Points Forever 1.1.0 (RankPointsForeverDB, data
-- version 2), in the format of its code. Every character is invented.
--
-- Characters: 1 and 3 are the same character, before and after the realm
-- hotfix of 20 November 2026; 2 is known by Honorable Kills Forever; 4 is not
-- known yet; 5 is the key of two characters named Elan (RPF cannot tell them
-- apart).
local DAY = 86400
local WEEK = 7 * DAY
local NOW = 1796738400 -- Tuesday 2026-12-08 14:00, the clock of the simulation
local W0 = 1796799600  -- key of the current week: next reset, Wednesday 2026-12-09 07:00

local function WeekOf(t)
    return W0 - math.floor((W0 - t - 1) / WEEK) * WEEK
end

-- A match recorded by RPF 1.1.0.
local function Full(t, char, key, name, result, gain, extra)
    local week = WeekOf(t)
    local m = {
        time = t, start = t - 1290, week = week, season = 1,
        seasonWeek = week == W0 and 2 or (week == W0 - WEEK and 1 or nil),
        char = char, level = 47, faction = "Alliance", bg = name, key = key, map = tonumber(key),
        result = result, cta = false, flags = "",
        gain = gain, gainInMatch = gain, gainAtEnd = 0, creditDelay = 2,
        before = 1500, after = 1500 + gain, rankBefore = 2, rankAfter = 2, capRank = 6, capTotal = 6750,
        capped = false, duration = 1140, inBG = 1250, hk = 14, kb = 3, deaths = 5, honor = 260,
        build = "1.60.1.64321",
    }
    for k, v in pairs(extra or {}) do
        m[k] = v
    end
    return m
end

return {
    version = 2,
    matches = {
        -- Taken from RPF 1.0 by RPF 1.1.0: only these fields.
        { time = NOW - 30 * DAY, char = 1, bg = "Warsong Gulch", key = "name:Warsong Gulch", result = "win",
            cta = false, gain = 80, capped = false, migrated = true },
        { time = NOW - 29 * DAY, char = 1, bg = "Arathi Basin", key = "529", result = "loss", cta = true,
            gain = 30, capped = false, migrated = true },
        Full(NOW - 21 * DAY, 1, "489", "Warsong Gulch", "win", 100, { level = 45 }),
        Full(NOW - 20 * DAY + 3600, 1, "529", "Arathi Basin", "loss", 25, { level = 45 }),
        Full(NOW - 10 * DAY, 3, "489", "Warsong Gulch", "win", 100, { level = 46 }),
        Full(NOW - 3 * DAY, 2, "2997", "Darkspear Islands", "win", 120, { level = 60 }),
        Full(NOW - 2 * DAY, 3, "489", "Warsong Gulch", "loss", 25,
            { cta = true, ctaBG = "Warsong Gulch", ctaSource = "calendar" }),
        Full(NOW - 2 * DAY + 1800, 4, "529", "Arathi Basin", "win", 110, { faction = "Horde", level = 52 }),
        Full(NOW - 2 * DAY + 3600, 4, "529", "Arathi Basin", "left", 0, { faction = "Horde", level = 52 }),
        Full(NOW - DAY, 5, "489", "Warsong Gulch", "win", 100, { faction = "Horde", level = 22 }),
        Full(NOW - DAY + 1800, 5, "2997", "Darkspear Islands", "loss", 30, { level = 58 }),
        -- The faction was hidden (RPF leaves the field out; false here, so
        -- that it replaces the default): both Elans could have played it.
        Full(NOW - DAY + 3600, 5, "529", "Arathi Basin", "win", 100, { faction = false, level = 20 }),
        Full(NOW - 5 * 3600, 3, "529", "Arathi Basin", "win", 40, { capped = true }),
    },
    weeks = {
        [W0 - 3 * WEEK] = { firstSeen = W0 - 3 * WEEK - 6 * DAY, lastSeen = W0 - 3 * WEEK - DAY, season = 1,
            capRank = 4, capTotal = 3900, cta = "Arathi Basin", ctaSource = "calendar",
            calendar = "Call to Arms: Arathi Basin" },
        [W0 - 2 * WEEK] = { firstSeen = W0 - 2 * WEEK - 6 * DAY, lastSeen = W0 - 2 * WEEK - DAY, season = 1,
            capRank = 5, capTotal = 5250 },
        [W0 - WEEK] = { firstSeen = W0 - WEEK - 6 * DAY, lastSeen = W0 - WEEK - 2 * DAY, season = 1,
            seasonWeek = 1, capRank = 5, capTotal = 5250 },
        [W0] = { firstSeen = W0 - 6 * DAY, lastSeen = NOW - 5 * 3600, season = 1, seasonWeek = 2, capRank = 6,
            capTotal = 6750, cta = "Warsong Gulch", ctaSource = "calendar;manual",
            calendar = "Call to Arms: Warsong Gulch;Darkmoon Faire" },
    },
    names = { ["489"] = "Warsong Gulch", ["529"] = "Arathi Basin", ["2997"] = "Darkspear Islands" },
    holiday = { name = "Warsong Gulch", expires = W0 },
    displayFrom = NOW - 25 * DAY,
    positions = { RankPointsForeverPanel = { x = 12, y = -40 } },
    characters = {
        ["Testchar-CAMWOW EU5 Realm 8 PvP"] = { id = 1 },
        ["Ardan-"] = { id = 2 },
        ["Testchar-"] = { id = 3 },
        ["Delia-"] = { id = 4 },
        ["Elan-"] = { id = 5 },
    },
    nextCharacterId = 5,
}
