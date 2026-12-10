-- Performance with a big history: 3,000 and 5,000 matches (5,000 is the
-- most kept). Times are measured with os.clock and written in the report;
-- the limits are wide on purpose, to catch a slow algorithm, not a slow
-- machine.
local T, H = ...
local Mock = H.Mock

local NOW = Mock.DEFAULT_NOW
local TABS = { "summary", "statistics", "characters" }
local LIMIT = 1.0 -- seconds, for any single action

local function BigWorld(count)
    local w = H.LoggedIn()
    local db = w.ns.db
    local base = NOW - count * 1800 - 3600
    for _, m in ipairs(H.ManyMatches(count, base)) do
        table.insert(db.matches, m)
    end
    -- As many finished queues as the add-on keeps (3,000).
    local keys = { "489", "529", "2997", "30" }
    for i = 1, 3000 do
        local t = base + i * 1800
        table.insert(db.queues, {
            char = "Testchar Brightwood", key = keys[(i % #keys) + 1], faction = (i % 2 == 0) and "Alliance" or "Horde",
            queuedAt = t - 400, popAt = t - 100, tag = 300 + (i % 200), src = "game", outcome = "entered",
            ended = t - 90, season = 1, cta = (i % 5 == 0) or nil,
        })
    end
    w.ns.Stats.Invalidate()
    return w
end

local function Time(fn)
    local start = os.clock()
    fn()
    return os.clock() - start
end

for _, count in ipairs({ 3000, 5000 }) do
    T.test(count .. " matches: statistics, tabs, a minute open, a new match", function()
        local w = BigWorld(count)
        local S, UI = w.ns.Stats, w.ns.UI
        local times, order = {}, {}
        local function measure(name, fn)
            times[name] = Time(fn)
            order[#order + 1] = name
        end

        measure("rank table", function()
            S.Invalidate()
            S.RankView()
        end)
        measure("battleground statistics", function()
            S.Invalidate()
            S.BattlegroundStats({ char = "all", period = "all", faction = "all", cta = "all",
                tagFaction = "Alliance" })
        end)
        for _, id in ipairs(TABS) do
            measure("tab " .. id, function()
                S.Invalidate()
                UI.ShowTab(id)
            end)
        end
        local statistics = UI.Page("statistics")
        T.eq(statistics.total.agg.matches, w.ns.Stats.BattlegroundStats({ char = "current", period = "season",
            faction = "all", cta = "all", bg = "all", tagFaction = "Alliance" }).total.matches)
        UI.ShowTab("summary")
        w:Queue(1, "Warsong Gulch")
        measure("a minute with the Summary open, in queue", function()
            w:Run(60, 1)
        end)
        w:QueueDrop(1)
        measure("new match recorded", function()
            w:PlayMatch("Warsong Gulch", 489, { points = 100, kills = 12 })
        end)
        measure("refresh after the match", function()
            UI.Refresh()
        end)
        measure("diagnostic", function()
            w.ns.Diagnostics.Build()
        end)
        T.ok(#w.ns.db.matches <= 5000, "never more than 5,000 matches")

        local parts = {}
        for _, name in ipairs(order) do
            parts[#parts + 1] = string.format("%s %.3f s", name, times[name])
        end
        T.Note(string.format("%s matches: %s", count == 3000 and "3,000" or "5,000", table.concat(parts, ", ")))
        for _, name in ipairs(order) do
            T.ok(times[name] < LIMIT, string.format("%s took %.3f s", name, times[name]))
        end
    end)
end

T.test("statistics are computed once until something changes", function()
    local w = BigWorld(3000)
    local S = w.ns.Stats
    local first = Time(function()
        S.RankView()
    end)
    local again = Time(function()
        for _ = 1, 20 do
            S.Measures()
        end
    end)
    T.ok(again <= first + 0.05, "measures come from the cache")
end)
