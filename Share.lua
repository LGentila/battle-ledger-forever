-- Battle Ledger Forever: share codes.
--
-- A player copies their code and pastes it on Discord or a forum; another
-- imports it. A code holds no name: the format version, the versions of the
-- add-on and of the game, the season, the week, the date, an anonymous
-- contributor identifier drawn once per account, and for each battleground
-- (by its instance identifier, never its name) the values measured by that
-- player. The format is described in docs/SHARE_CODE.md.
--
-- Imported values ("community") are kept apart from your own statistics and
-- are used as starting values until you have your own measures.

local _, ns = ...
local L = ns.L

local Sh = {}
ns.Share = Sh

local FORMAT = "1"
local PREFIX = "BLF" .. FORMAT .. ":"
local MAX_LENGTH = 999
local MAX_AGE = 120 * 86400
local FUTURE_TOLERANCE = 3600 -- computer clocks are not all exact
local MAX_COUNT = 100000

-- The values of a battleground, in the order of the code, with their limits.
local SLOTS = {
    { name = "pw", min = 0, max = 500 },     -- rank points, win
    { name = "pl", min = 0, max = 500 },     -- rank points, loss
    { name = "pwh", min = 0, max = 500 },    -- rank points, win in Call to Arms
    { name = "plh", min = 0, max = 500 },    -- rank points, loss in Call to Arms
    { name = "ta", min = 0, max = 7200 },    -- queue time (s), Alliance
    { name = "th", min = 0, max = 7200 },    -- queue time (s), Horde
    { name = "d", min = 60, max = 10800 },   -- match duration (s)
    { name = "hw", min = 0, max = 10000 },   -- honor, win
    { name = "hl", min = 0, max = 10000 },   -- honor, loss
}
Sh.SLOTS = SLOTS

-- Slots of a value asked by the statistics: field, then result or faction.
local SLOT_OF = {
    points = { win = { "pw" }, loss = { "pl" } },
    pointsCta = { win = { "pwh" }, loss = { "plh" } },
    tag = { Alliance = { "ta" }, Horde = { "th" }, all = { "ta", "th" } },
    duration = { all = { "d" } },
    honor = { win = { "hw" }, loss = { "hl" } },
}
-- Means are combined as means; medians as medians.
local IS_MEAN = { duration = true, honor = true }

---------------------------------------------------------------------------
-- Encoding
---------------------------------------------------------------------------
local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"

-- Whole number of zero or more in base 36 (digits and lower-case letters).
local function Enc(n)
    n = tonumber(n)
    if not n or n ~= n or n < 0 or n == math.huge then
        return ""
    end
    n = math.floor(n + 0.5)
    if n == 0 then
        return "0"
    end
    local out = {}
    while n > 0 do
        local d = n % 36
        table.insert(out, 1, DIGITS:sub(d + 1, d + 1))
        n = (n - d) / 36
    end
    return table.concat(out)
end
Sh.Enc = Enc

-- nil for an empty field, false for a field that is not a number.
local function Dec(s)
    if s == nil or s == "" then
        return nil
    end
    if not s:match("^[0-9a-z]+$") or #s > 10 then
        return false
    end
    return tonumber(s, 36)
end

-- Like Adler-32, with additions only (Lua 5.1 has no bit operations).
local function Checksum(text)
    local a, b = 1, 0
    for i = 1, #text do
        a = (a + text:byte(i)) % 65521
        b = (b + a) % 65521
    end
    return Enc(b * 65536 + a)
end
Sh.Checksum = Checksum

-- Splits a text, keeping the empty parts.
local function Split(text, sep)
    local parts, start = {}, 1
    while true do
        local i = text:find(sep, start, true)
        if not i then
            parts[#parts + 1] = text:sub(start)
            return parts
        end
        parts[#parts + 1] = text:sub(start, i - 1)
        start = i + 1
    end
end

-- A version number in the code: "1.60.1" becomes "1-60-1".
local function VersionTag(text)
    text = tostring(text or ""):lower():gsub("%.", "-"):gsub("[^%w%-]", "")
    return text
end

local function VersionText(tag)
    return (tag:gsub("%-", "."))
end

-- data = { version, build, season, week, time, contributor,
--          values = { [key] = { list = key, pw = { value, count }, ... } } }
function Sh.Encode(data)
    local parts = {
        VersionTag(data.version), VersionTag(data.build), Enc(data.season), Enc(data.week), Enc(data.time),
        data.contributor or "",
    }
    local keys = {}
    for key in pairs(data.values or {}) do
        if tonumber(key) then
            keys[#keys + 1] = key
        end
    end
    table.sort(keys, function(a, b)
        return tonumber(a) < tonumber(b)
    end)
    for _, key in ipairs(keys) do
        local v = data.values[key]
        local fields = { Enc(key), Enc(v.list) }
        for _, slot in ipairs(SLOTS) do
            local pair = v[slot.name]
            fields[#fields + 1] = pair and Enc(pair[1]) or ""
            fields[#fields + 1] = pair and Enc(pair[2]) or ""
        end
        while #fields > 2 and fields[#fields] == "" do
            fields[#fields] = nil
        end
        parts[#parts + 1] = table.concat(fields, "-")
    end
    local payload = table.concat(parts, ".")
    return PREFIX .. payload .. "." .. Checksum(payload)
end

-- Reads a code. Returns the data, or nil and the reason ("prefix",
-- "version", "checksum", "format") with an argument.
function Sh.Decode(code)
    code = tostring(code or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local version, rest = code:match("^[Bb][Ll][Ff](%d+):(.*)$")
    if not version then
        return nil, "prefix"
    end
    if version ~= FORMAT then
        return nil, "version", "BLF" .. version
    end
    local payload, sum = rest:match("^(.*)%.([0-9a-z]+)$")
    if not payload or not payload:match("^[0-9a-z%.%-]+$") then
        return nil, "format"
    end
    if Checksum(payload) ~= sum then
        return nil, "checksum"
    end
    local parts = Split(payload, ".")
    if #parts < 6 then
        return nil, "format"
    end
    local data = {
        version = VersionText(parts[1]), build = VersionText(parts[2]),
        season = Dec(parts[3]), week = Dec(parts[4]), time = Dec(parts[5]), contributor = parts[6],
        values = {}, broken = 0,
    }
    if data.season == false or data.week == false or not data.time
        or not data.contributor:match("^[0-9a-z]+$") or #data.contributor > 16 then
        return nil, "format"
    end
    for i = 7, #parts do
        local fields = Split(parts[i], "-")
        local key, list = Dec(fields[1]), Dec(fields[2])
        if not key or list == false then
            return nil, "format"
        end
        -- Fields after the known ones (added by a later version) are left out.
        local v = { list = list and tostring(list) or nil }
        for j, slot in ipairs(SLOTS) do
            local value, count = Dec(fields[1 + 2 * j]), Dec(fields[2 + 2 * j])
            if value == false or count == false then
                return nil, "format"
            elseif value and count then
                v[slot.name] = { value, count }
            elseif value or count then
                data.broken = data.broken + 1 -- half a value: not used
            end
        end
        data.values[tostring(key)] = data.values[tostring(key)] or v
    end
    return data
end

---------------------------------------------------------------------------
-- Your code
---------------------------------------------------------------------------
-- Your own measures, per battleground with an instance identifier.
function Sh.Collect()
    local db = ns.db
    local S = ns.Stats
    local keys = {}
    for _, list in ipairs({ db.matches, db.queues }) do
        for _, record in ipairs(list) do
            local key = record.key
            if type(key) == "string" and key:match("^%d+$") then
                keys[key] = true
            end
        end
    end
    local listOf = {}
    for listKey, key in pairs(db.bgAliases) do
        if type(key) == "string" and key ~= listKey and tostring(listKey):match("^%d+$") then
            listOf[key] = listKey
        end
    end
    local measures = S.Measures()
    local values, count = {}, 0
    for key in pairs(keys) do
        local v, any = { list = listOf[key] }, false
        local function put(name, value, n)
            if value and n and n > 0 then
                v[name] = { ns.Round(value), n }
                any = true
                count = count + 1
            end
        end
        local slots = measures.slots[key]
        local counts = measures.counts[key]
        for name, slot in pairs({ pw = "win", pl = "loss", pwh = "winH", plh = "lossH" }) do
            local samples = slots and slots[slot]
            if samples and #samples > 0 then
                put(name, ns.Median(samples), counts[slot])
            end
        end
        for name, faction in pairs({ ta = "Alliance", th = "Horde" }) do
            local value, source, n = S.QueueTime(key, faction)
            if source == "measured" then
                put(name, value, n)
            end
        end
        local duration, durationSource, durationN = S.Duration(key)
        if durationSource == "measured" then
            put("d", duration, durationN)
        end
        for name, result in pairs({ hw = "win", hl = "loss" }) do
            local value, source, n = S.Honor(key, result)
            if source == "measured" then
                put(name, value, n)
            end
        end
        if any then
            values[key] = v
        end
    end
    return values, count
end

-- Your code, or nil when there is nothing to share yet. Second value: the
-- number of values in it.
function Sh.MakeCode()
    local db = ns.db
    local values, count = Sh.Collect()
    if count == 0 then
        return nil, 0
    end
    local state = ns.Rank.GetState()
    local data = {
        version = ns.AddonVersion(), build = ns.GameBuild(), season = ns.CurrentSeason(),
        week = state and state.week, time = time(), contributor = db.contributorId, values = values,
    }
    local code = Sh.Encode(data)
    -- Never 1,000 characters: the battlegrounds with the fewest measures go first.
    while #code > MAX_LENGTH do
        local worst, worstN
        for key, v in pairs(values) do
            local n = 0
            for _, slot in ipairs(SLOTS) do
                n = n + (v[slot.name] and v[slot.name][2] or 0)
            end
            if not worstN or n < worstN then
                worst, worstN = key, n
            end
        end
        values[worst] = nil
        code = Sh.Encode(data)
    end
    return code, count
end

---------------------------------------------------------------------------
-- Importing codes
---------------------------------------------------------------------------
local ERRORS = {
    prefix = "SHARE_ERR_PREFIX", version = "SHARE_ERR_VERSION", checksum = "SHARE_ERR_CHECKSUM",
    format = "SHARE_ERR_FORMAT",
}

local function Plausible(slot, pair)
    local value, count = pair[1], pair[2]
    return value >= slot.min and value <= slot.max and count >= 1 and count <= MAX_COUNT
end

-- Imports one code. Returns true or false, and the message for the player.
function Sh.Import(code)
    local db = ns.db
    local data, reason, arg = Sh.Decode(code)
    if not data then
        local text = L[ERRORS[reason]]
        return false, arg and text:format(arg) or text
    end
    if data.contributor == db.contributorId then
        return false, L.SHARE_ERR_OWN
    end
    local now = time()
    if data.time > now + FUTURE_TOLERANCE then
        return false, L.SHARE_ERR_FUTURE
    elseif data.time < now - MAX_AGE then
        return false, L.SHARE_ERR_OLD
    end
    local existing = db.community[data.contributor]
    if type(existing) == "table" and (tonumber(existing.time) or 0) > data.time then
        return false, L.SHARE_ERR_OLDER:format(data.contributor)
    end
    local values, count, skipped = {}, 0, data.broken
    for key, v in pairs(data.values) do
        local kept, any = { list = v.list }, false
        for _, slot in ipairs(SLOTS) do
            local pair = v[slot.name]
            if pair then
                if Plausible(slot, pair) then
                    kept[slot.name] = { pair[1], pair[2] }
                    count = count + 1
                    any = true
                else
                    skipped = skipped + 1
                end
            end
        end
        if any then
            values[key] = kept
        end
    end
    if count == 0 then
        return false, L.SHARE_ERR_EMPTY
    end
    local season = data.season
    if season and season > 1000 then
        season = nil
    end
    local week = data.week
    if week and week > 200 then
        week = nil
    end
    db.community[data.contributor] = {
        time = data.time, version = data.version, build = data.build, season = season, week = week,
        imported = now, values = values,
    }
    ns.Stats.Invalidate()
    ns.Fire("COMMUNITY_CHANGED")
    ns.Log("share", "code imported: %d values, %d out of range, replaces %s", count, skipped, existing ~= nil)
    local message = (existing and L.SHARE_REPLACED or L.SHARE_OK):format(data.contributor, count)
    if skipped > 0 then
        message = message .. " " .. L.SHARE_SKIPPED:format(skipped)
    end
    return true, message
end

-- Imports every code found in a text (one or more, pasted with other
-- words). Returns the messages for the player.
function Sh.ImportText(text)
    text = tostring(text or "")
    local messages = {}
    for version, payload in text:gmatch("[Bb][Ll][Ff](%d+):([%w%.%-]+)") do
        payload = payload:gsub("[%.%-]+$", "") -- the end of a sentence
        local _, message = Sh.Import("BLF" .. version .. ":" .. payload)
        messages[#messages + 1] = message
    end
    if #messages == 0 then
        local trimmed = text:gsub("^%s+", ""):gsub("%s+$", "")
        if trimmed ~= "" then
            messages[1] = trimmed:find("%s") and L.SHARE_NONE_FOUND or L.SHARE_ERR_PREFIX
        end
    end
    return messages
end

---------------------------------------------------------------------------
-- Community values
---------------------------------------------------------------------------
-- The values of a contributor for a battleground: under its key, under the
-- other identifier of the same battleground (the game's list and the
-- instance can number it differently), or under the list identifier the
-- contributor gave.
local function FindValues(contribution, key)
    local values = type(contribution) == "table" and contribution.values
    if type(values) ~= "table" then
        return nil
    end
    if values[key] then
        return values[key]
    end
    local aliases = ns.db.bgAliases
    local alias = aliases[key]
    if type(alias) == "string" and values[alias] then
        return values[alias]
    end
    for listKey, instanceKey in pairs(aliases) do
        if instanceKey == key and values[listKey] then
            return values[listKey]
        end
    end
    for _, v in pairs(values) do
        if type(v) == "table" and v.list == key then
            return v
        end
    end
    return nil
end

local function WeightedMedian(entries, total)
    table.sort(entries, function(a, b)
        return a[1] < b[1]
    end)
    local half, sum = total / 2, 0
    for _, pair in ipairs(entries) do
        sum = sum + pair[2]
        if sum >= half then
            return pair[1]
        end
    end
    return entries[#entries][1]
end

local function WeightedMean(entries, total)
    local sum = 0
    for _, pair in ipairs(entries) do
        sum = sum + pair[1] * pair[2]
    end
    return sum / total
end

-- A value of the community: value, number of measures, number of players.
-- field: "points", "pointsCta" or "honor" (sub: "win" or "loss"), "tag"
-- (sub: faction, or nil for both), "duration".
function Sh.CommunityValue(key, field, sub)
    local db = ns.db
    local slots = SLOT_OF[field] and SLOT_OF[field][sub or "all"]
    if not (db and key and slots) then
        return nil
    end
    local entries, total, players = {}, 0, 0
    for _, contribution in pairs(db.community) do
        local v = FindValues(contribution, key)
        if v then
            local used = false
            for _, name in ipairs(slots) do
                local pair = v[name]
                if type(pair) == "table" and tonumber(pair[1]) and tonumber(pair[2]) and pair[2] > 0 then
                    entries[#entries + 1] = { pair[1], pair[2] }
                    total = total + pair[2]
                    used = true
                end
            end
            if used then
                players = players + 1
            end
        end
    end
    if #entries == 0 then
        return nil
    end
    local value = IS_MEAN[field] and WeightedMean(entries, total) or WeightedMedian(entries, total)
    return value, total, players
end

-- Number of players whose code was imported.
function Sh.ContributorCount()
    local n = 0
    for _ in pairs(ns.db and ns.db.community or {}) do
        n = n + 1
    end
    return n
end

-- Deletes every imported code.
function Sh.Clear()
    local db = ns.db
    for id in pairs(db.community) do
        db.community[id] = nil
    end
    ns.Stats.Invalidate()
    ns.Fire("COMMUNITY_CHANGED")
    ns.Log("share", "community values deleted")
end
