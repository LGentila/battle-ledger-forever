-- Shared helpers for the test files: worlds with the add-on loaded, test data.

local Mock = require("mock.wow")
local Loader = require("lib.loader")
local T = require("lib.test")

local H = {}
H.Mock = Mock

function H.Init(root)
    H.root = root
    H.loader = Loader.New(root)
end

-- A new world, with the add-on ready to be loaded.
function H.World(opts)
    local world = Mock.NewWorld(opts)
    world.loader = H.loader
    table.insert(T.worlds, world)
    return world
end

-- A new world where the character has just logged in.
function H.LoggedIn(opts)
    local world = H.World(opts)
    world:Login(opts)
    return world
end

-- Loads a test data file (a Lua file returning a table) as a fresh copy.
function H.Fixture(name)
    local chunk = assert(loadfile(H.root .. "/tests/fixtures/" .. name .. ".lua"))
    return chunk()
end

-- A match record in the add-on's format, for statistics tests.
function H.Match(fields)
    local m = {
        time = 1796700000, start = 1796698800, char = "Testchar Brightwood", key = "489",
        result = "win", gain = 100, duration = 1100, inBG = 1150, stay = 1170,
        faction = "Alliance", season = 1, level = 47,
    }
    for k, v in pairs(fields or {}) do
        m[k] = v
    end
    return m
end

-- Builds many matches quickly, for the performance tests.
function H.ManyMatches(count, base)
    local keys = { "489", "529", "2997", "30" }
    local results = { "win", "loss", "win", "loss", "win", "draw", "left" }
    local chars = { "Testchar Brightwood", "Ardan Stonebrook", "Brisa Vale" }
    local list = {}
    base = base or (1796738400 - count * 1800)
    for i = 1, count do
        local key = keys[(i % #keys) + 1]
        local result = results[(i % #results) + 1]
        local t = base + i * 1800
        list[i] = {
            time = t, start = t - 1300, ended = t - 40, left = t - 3, char = chars[(i % #chars) + 1],
            key = key, result = result, cta = (i % 5 == 0) or nil,
            gain = result == "win" and 100 or (result == "loss" and 25 or 0),
            duration = 900 + (i % 600), inBG = 1000 + (i % 600), stay = 1030 + (i % 600),
            honor = 150 + (i % 120), hk = i % 60, hkScore = i % 61, kb = i % 12, deaths = i % 9,
            damage = 40000 + i, healing = 10000 + i, queueTime = 120 + (i % 400),
            faction = (i % 2 == 0) and "Alliance" or "Horde", season = 1, seasonWeek = 2, week = 1796799600,
            level = 47, day = os.date("!%Y-%m-%d", t), before = 1000, after = 1100, rankBefore = 2, rankAfter = 2,
            capRank = 6, capTotal = 6750,
        }
    end
    return list
end

return H
