-- CSV export.
local T, H = ...
local Mock = H.Mock

local NOW = Mock.DEFAULT_NOW

-- The lines of a section of the export, without its title.
local function Section(text, name)
    local lines, inside = {}, false
    for line in (text .. "\n"):gmatch("(.-)\n") do
        if line:match("^%[") then
            inside = line == "[" .. name .. "]"
        elseif inside and line ~= "" then
            lines[#lines + 1] = line
        end
    end
    return lines
end

-- Splits a CSV line (fields may be quoted).
local function Fields(line)
    local fields, pos = {}, 1
    while pos <= #line + 1 do
        if line:sub(pos, pos) == '"' then
            local value, i = "", pos + 1
            while true do
                local q = line:find('"', i, true)
                if line:sub(q + 1, q + 1) == '"' then
                    value = value .. line:sub(i, q)
                    i = q + 2
                else
                    value = value .. line:sub(i, q - 1)
                    pos = q + 2
                    break
                end
            end
            fields[#fields + 1] = value
        else
            local comma = line:find(",", pos, true) or (#line + 1)
            fields[#fields + 1] = line:sub(pos, comma - 1)
            pos = comma + 1
        end
    end
    return fields
end

local function Column(header, name)
    for i, field in ipairs(Fields(header)) do
        if field == name then
            return i
        end
    end
    error("no column " .. name)
end

local function WorldWithData(count)
    local w = H.LoggedIn()
    local db = w.ns.db
    for _, m in ipairs(H.ManyMatches(count, NOW - count * 1800 - 3600)) do
        table.insert(db.matches, m)
    end
    table.insert(db.queues, { ended = NOW - 600, char = "Ardan Stonebrook", key = "529", faction = "Horde",
        outcome = "entered", tag = 312.4, src = "game", est = 280, count = 2, season = 1 })
    db.weeks[1796799600] = { season = 1, seasonWeek = 2, capRank = 6, capTotal = 6750, prevCapRank = 5,
        prevCapTotal = 5250, cta = "Warsong Gulch", ctaSource = "calendar", firstSeen = NOW - 3600, lastSeen = NOW }
    w.ns.Stats.Invalidate()
    return w
end

T.test("the export holds every match, queue and week, characters numbered", function()
    local w = WorldWithData(30)
    local ns = w.ns
    local text, matches, weeks = ns.Export.Build(false)
    T.eq(matches, 30)
    T.eq(weeks, 1)
    T.contains(text, "# Battle Ledger Forever 1.0.0, data export")
    T.contains(text, "game 1.60.1.64321, client enUS")
    local rows = Section(text, "matches")
    T.eq(#rows, 31, "a header and one line per match")
    local header = rows[1]
    for _, name in ipairs({ "end_time", "character", "battleground", "instance_id", "result", "gain", "capped",
        "queue_s", "honor", "damage", "healing", "time_in_bg_s", "stay_s" }) do
        Column(header, name)
    end
    local columns = #Fields(header)
    for i = 2, #rows do
        T.eq(#Fields(rows[i]), columns, "same number of fields on line " .. i)
    end
    local first = Fields(rows[2])
    local m = ns.db.matches[1]
    T.eq(first[Column(header, "end_time")], os.date("!%Y-%m-%d %H:%M:%S", m.time))
    T.eq(first[Column(header, "battleground")], ns.BG.Name(m.key))
    T.eq(first[Column(header, "result")], m.result)
    T.eq(first[Column(header, "character")], tostring(ns.db.charIds[m.char]), "a number")
    for _, name in ipairs({ "Testchar", "Brightwood", "Ardan", "Stonebrook", "Brisa" }) do
        T.notContains(text, name, "no character name by default")
    end
    T.eq(#Section(text, "queues"), 2)
    T.contains(Section(text, "queues")[2], ",Horde,entered,312,game,280,2,,1,0")
    T.eq(#Section(text, "weeks"), 2)
    T.contains(Section(text, "weeks")[2], "2026-12-02,1,2,6,6750,5,5250,Warsong Gulch,calendar,")
    T.eq(Section(text, "ranks")[2], "1,750")
    -- With the names.
    local named = ns.Export.Build(true)
    T.contains(named, "Testchar Brightwood")
    T.contains(named, "Ardan Stonebrook")
end)

T.test("fields with commas or quotes are quoted", function()
    local w = H.LoggedIn()
    local ns = w.ns
    ns.db.bgNames["489"] = 'Gulch, the "Warsong"'
    table.insert(ns.db.matches, H.Match({ time = NOW - 100, key = "489" }))
    local rows = Section(ns.Export.Build(false), "matches")
    T.contains(rows[2], '"Gulch, the ""Warsong"""')
    T.eq(Fields(rows[2])[Column(rows[1], "battleground")], 'Gulch, the "Warsong"')
    T.eq(ns.Export.CsvField(true), "1")
    T.eq(ns.Export.CsvField(nil), "")
    T.eq(ns.Export.CsvField(Mock.Secret(5)), "", "a secret value is never written")
end)

T.test("the summary gives the rank points of each battleground", function()
    local w = H.LoggedIn()
    local ns = w.ns
    for i, gain in ipairs({ 100, 90, 110, 100 }) do
        table.insert(ns.db.matches, H.Match({ time = NOW - 10000 + i, key = "489", result = "win", gain = gain }))
    end
    table.insert(ns.db.matches, H.Match({ time = NOW - 5000, key = "489", result = "win", gain = 150, cta = true }))
    table.insert(ns.db.matches, H.Match({ time = NOW - 4000, key = "489", result = "win", gain = 40, capped = true }))
    table.insert(ns.db.matches, H.Match({ time = NOW - 3000, key = "529", result = "loss", gain = 25 }))
    local rows = Section(ns.Export.Build(false), "summary")
    T.eq(rows[1], "battleground,instance_id,result,call_to_arms,matches,median,min,max")
    T.eq(rows[2], "Arathi Basin,529,loss,0,1,25,25,25")
    T.eq(rows[3], "Warsong Gulch,489,win,0,4,100,90,110", "a capped match is not a measure")
    T.eq(rows[4], "Warsong Gulch,489,win,1,1,150,150,150")
end)

T.test("5,000 matches are exported in less than a second", function()
    local w = WorldWithData(5000)
    local started = os.clock()
    local text, matches = w.ns.Export.Build(false)
    local elapsed = os.clock() - started
    T.eq(matches, 5000)
    T.ok(#text > 100000)
    T.ok(elapsed < 1, ("export took %.2f s"):format(elapsed))
    T.Note(("export of 5,000 matches: %.3f s"):format(elapsed))
end)
