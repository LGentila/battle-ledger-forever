-- Battle Ledger Forever: taking the data of Honorable Kills Forever (HKF)
-- and Rank Points Forever (RPF).
--
-- Both add-ons are optional dependencies: when they are enabled, they load
-- first, and their saved variables (HonorableKillsForeverDB,
-- RankPointsForeverDB) can be read at the ADDON_LOADED of Battle Ledger
-- Forever, never before. They are only read, never changed: every value is
-- copied.
--
-- The import runs by itself the first time each add-on's data is found, then
-- only with the button of the options. Running it again creates no
-- duplicate: a match is a duplicate if the same character played the same
-- battleground and the match ended (or started) within 5 seconds of another;
-- kill counts of a day are merged keeping the highest one.
--
-- RPF names characters by "Name-Realm", without the surname: its matches are
-- linked to a character by first name. Several RPF numbers with the same
-- first name (before and after the realm hotfix of 20 November 2026) are the
-- same character. If one known character has this first name, the matches
-- are its own. Otherwise they wait under "rpf:<first name>" until a
-- character with this first name logs in and is the only one; when two
-- characters share it, the faction and level of each match can decide.

local _, ns = ...
local L = ns.L

local I = {}
ns.Import = I

local DUPLICATE_WINDOW = 5 -- seconds
local WEEK = 7 * 86400
local VALID_RESULTS = { win = true, loss = true, draw = true, left = true, unknown = true }

-- Fields of an RPF match copied as they are (numbers and strings only).
local RPF_FIELDS = {
    "start", "week", "season", "seasonWeek", "level", "faction", "map", "ctaBG", "ctaSource", "flags",
    "gainInMatch", "gainAtEnd", "creditDelay", "before", "after", "rankBefore", "rankAfter", "capRank",
    "capTotal", "duration", "inBG", "hk", "kb", "deaths", "honor", "build",
}

I.messages = {} -- summary of the import made at loading, written after login

-- A saved variable of another add-on, or nil. Read only.
local function Source(name)
    local value = _G[name]
    if type(value) == "table" then
        return value
    end
    return nil
end

local function AddonVersion(name)
    local getMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    return ns.String(ns.SafeCall(getMetadata, name, "Version"))
end

local function IsAddonLoaded(name)
    local loaded = C_AddOns and ns.SafeCall(C_AddOns.IsAddOnLoaded, name)
    return loaded == true
end

---------------------------------------------------------------------------
-- Characters of RPF
---------------------------------------------------------------------------
-- Known characters with this first name. Entries without a surname (keys of
-- the time of realms) only count when no entry has a surname: they are
-- older keys of the same characters.
local function Candidates(firstName)
    local withSurname, without = {}, {}
    for key, entry in pairs(ns.db.characters) do
        if type(entry) == "table" and (entry.name or ns.FirstName(key)) == firstName then
            if entry.surname then
                table.insert(withSurname, key)
            else
                table.insert(without, key)
            end
        end
    end
    table.sort(withSurname)
    table.sort(without)
    if #withSurname > 0 then
        return withSurname
    end
    return without
end

-- The character a match belongs to, or nil when it can't be decided. A
-- character is left out when it cannot have played the match: another
-- faction, a lower level, or fewer honorable kills in its whole life than in
-- this match alone (a level and a lifetime count never go down). The last
-- rule tells a fighter from a bank character with the same first name.
local function Pick(candidates, m)
    if #candidates == 1 then
        return candidates[1]
    end
    local fits = {}
    for _, key in ipairs(candidates) do
        local entry = ns.db.characters[key]
        local ok = true
        if m.faction and entry.faction and m.faction ~= entry.faction then
            ok = false
        end
        if ok and m.level and entry.level and m.level > entry.level then
            ok = false -- a character's level never goes down
        end
        local lifetime, kills = tonumber(entry.kills), tonumber(m.hk)
        if ok and lifetime and kills and kills > lifetime then
            ok = false -- nor its lifetime count of honorable kills
        end
        if ok then
            table.insert(fits, key)
        end
    end
    if #fits == 1 then
        return fits[1]
    end
    return nil
end

-- Links the waiting RPF matches to their character when it can be decided.
function I.ResolvePending()
    local db = ns.db
    if not db then
        return 0
    end
    local candidatesOf, moved = {}, 0
    for _, m in ipairs(db.matches) do
        local char = m.char
        if type(char) == "string" and char:sub(1, 4) == "rpf:" and char:sub(5, 5) ~= "#" then
            local first = char:sub(5)
            local candidates = candidatesOf[first]
            if not candidates then
                candidates = Candidates(first)
                candidatesOf[first] = candidates
            end
            local target = Pick(candidates, m)
            if target then
                m.char = target
                ns.CharacterNumber(target)
                moved = moved + 1
            end
        end
    end
    if moved > 0 then
        ns.Stats.Invalidate()
        ns.Log("import", "%d waiting matches of Rank Points Forever linked", moved)
    end
    I.UpdatePending()
    return moved
end

-- First names whose matches still wait for their character, with their
-- number (imports.pendingRpf), and the number of these matches.
function I.UpdatePending()
    local db = ns.db
    if not db then
        return 0
    end
    local list, total = {}, 0
    for _, m in ipairs(db.matches) do
        local first = type(m.char) == "string" and m.char:match("^rpf:(.+)$")
        if first then
            list[first] = (list[first] or 0) + 1
            total = total + 1
        end
    end
    db.imports.pendingRpf = total > 0 and list or nil
    return total
end

-- True when several known characters have this first name: its waiting
-- matches stay as they are until something tells the characters apart.
function I.IsShared(firstName)
    return ns.db ~= nil and #Candidates(firstName) > 1
end

-- The waiting matches in two groups: those of a first name no known
-- character has (they wait for its first login), and those of a first name
-- shared by several characters.
function I.PendingParts()
    local waiting, shared = 0, 0
    for first, n in pairs(ns.db and ns.db.imports.pendingRpf or {}) do
        if I.IsShared(first) then
            shared = shared + n
        else
            waiting = waiting + n
        end
    end
    return waiting, shared
end

-- The lines of the summary about the waiting matches.
function I.PendingLines(lines)
    local waiting, shared = I.PendingParts()
    if waiting > 0 then
        table.insert(lines, L.IMPORT_RPF_PENDING:format(waiting))
    end
    if shared > 0 then
        table.insert(lines, L.IMPORT_RPF_SHARED:format(shared))
    end
    return lines
end

---------------------------------------------------------------------------
-- Duplicates
---------------------------------------------------------------------------
-- Matches are indexed by first name, battleground and time (in buckets of
-- 10 seconds): the same match recorded by both add-ons has the same first
-- name, even when its character is not linked yet.
local function IndexKeys(m)
    local first = ns.FirstName(m.char) or "?"
    return first .. "|" .. tostring(m.key) .. "|"
end

local function AddToIndex(index, m)
    local base = IndexKeys(m)
    for kind, t in pairs({ t = m.time, s = m.start }) do
        if type(t) == "number" then
            local bucket = base .. kind .. math.floor(t / 10)
            local list = index[bucket]
            if not list then
                list = {}
                index[bucket] = list
            end
            table.insert(list, t)
        end
    end
end

local function IsDuplicate(index, m)
    local base = IndexKeys(m)
    for kind, t in pairs({ t = m.time, s = m.start }) do
        if type(t) == "number" then
            for b = math.floor((t - DUPLICATE_WINDOW) / 10), math.floor((t + DUPLICATE_WINDOW) / 10) do
                local list = index[base .. kind .. b]
                if list then
                    for _, other in ipairs(list) do
                        if math.abs(other - t) <= DUPLICATE_WINDOW then
                            return true
                        end
                    end
                end
            end
        end
    end
    return false
end

---------------------------------------------------------------------------
-- Honorable Kills Forever
---------------------------------------------------------------------------
-- Characters (same "Name Surname" key), lifetime kills, days, class and
-- ignored characters. Not the positions nor the display settings.
function I.ImportHKF(source)
    local db = ns.db
    local characters, days = 0, 0
    for key, entry in pairs(type(source.characters) == "table" and source.characters or {}) do
        if type(key) == "string" and key ~= "" and type(entry) == "table" then
            local target = db.characters[key]
            local isNew = type(target) ~= "table"
            if isNew then
                target = {}
                db.characters[key] = target
            end
            target.name = target.name or ns.String(entry.name) or ns.FirstName(key)
            target.surname = target.surname or ns.String(entry.surname)
            if target.realm == nil and type(entry.realm) == "string" then
                target.realm = entry.realm
            end
            target.class = target.class or ns.String(entry.class)
            -- The highest count; a 0 counts too: it tells a bank character
            -- from a fighter with the same first name.
            local kills, known = tonumber(entry.kills), tonumber(target.kills)
            if kills and kills >= 0 and (not known or kills > known) then
                target.kills = kills
            end
            if type(entry.days) == "table" then
                target.days = type(target.days) == "table" and target.days or {}
                for day, count in pairs(entry.days) do
                    count = tonumber(count)
                    if type(day) == "string" and day:match("^%d%d%d%d%-%d%d%-%d%d$") and count and count > 0 then
                        days = days + 1
                        if count > (tonumber(target.days[day]) or 0) then
                            target.days[day] = count
                        end
                    end
                end
            end
            -- Ignored in HKF: ignored here too, unless it was already known.
            if isNew and entry.ignored then
                target.ignored = true
            end
            characters = characters + 1
        end
    end
    db.imports.hkf = { time = time(), version = AddonVersion("HonorableKillsForever"), characters = characters,
        days = days }
    ns.Log("import", "Honorable Kills Forever: %d characters, %d days", characters, days)
    return characters, days
end

-- The first build of 1.0.0 left out the counts of 0 kills, needed to tell a
-- bank character from a fighter: a missing count is taken from HKF while its
-- data is there. Never changes a count already known.
function I.FillMissingKills(source)
    local filled = 0
    for key, entry in pairs(type(source.characters) == "table" and source.characters or {}) do
        local target = type(key) == "string" and ns.db.characters[key]
        local kills = type(entry) == "table" and tonumber(entry.kills)
        if type(target) == "table" and target.kills == nil and kills and kills >= 0 then
            target.kills = kills
            filled = filled + 1
        end
    end
    if filled > 0 then
        ns.Log("import", "Honorable Kills Forever: %d missing kill counts taken", filled)
    end
    return filled
end

---------------------------------------------------------------------------
-- Rank Points Forever
---------------------------------------------------------------------------
-- First name of each RPF character number ("Name-Realm": what is before
-- the first "-").
local function RpfFirstNames(source)
    local byId = {}
    for key, data in pairs(type(source.characters) == "table" and source.characters or {}) do
        local id = type(data) == "table" and tonumber(data.id)
        if type(key) == "string" and id then
            byId[id] = key:match("^([^%-]+)") or key
        end
    end
    return byId
end

-- Battleground key of an RPF match, with what Battle Ledger Forever knows.
local function MatchKey(key, name)
    local db = ns.db
    if type(key) ~= "string" or key == "" then
        key = nil
    end
    local byName = key and key:match("^name:(.+)$")
    if byName or not key then
        local found = ns.BG.KeyForName(byName or name)
        if found then
            key = found
        elseif not key and ns.String(name) then
            key = "name:" .. name
        end
    end
    if key and type(db.bgAliases[key]) == "string" then
        key = db.bgAliases[key]
    end
    return key
end

local function ConvertMatch(m, firstNames)
    local id = tonumber(m.char)
    local first = id and firstNames[id]
    local key = MatchKey(m.key, m.bg)
    if not key then
        return nil
    end
    local record = {
        time = m.time,
        char = first and ("rpf:" .. first) or ("rpf:#" .. tostring(id or "?")),
        key = key,
        result = VALID_RESULTS[m.result] and m.result or "unknown",
        imported = "rpf",
    }
    for _, field in ipairs(RPF_FIELDS) do
        local value = m[field]
        if type(value) == "number" or type(value) == "string" then
            record[field] = value
        end
    end
    if m.cta == true then
        record.cta = true
    end
    if m.capped == true then
        record.capped = true
    end
    if m.migrated then
        record.migrated = true
    end
    local gain = tonumber(m.gain)
    if gain and gain >= 0 then
        record.gain = gain
    end
    record.day = ns.DayKeyForTime(m.time)
    local db = ns.db
    if ns.String(m.bg) and not key:match("^name:") and type(db.bgNames[key]) ~= "string" then
        db.bgNames[key] = m.bg
    end
    return record
end

-- Matches of an RPF 1.0 history never migrated by RPF 1.1.0 (only the
-- fields of that time).
local function HistoryMatches(source, firstNames)
    local list = {}
    local learned = type(source.learned) == "table" and source.learned or {}
    for charKey, data in pairs(type(source.characters) == "table" and source.characters or {}) do
        if type(data) == "table" and type(data.history) == "table" then
            local id = tonumber(data.id)
            local first = type(charKey) == "string" and (charKey:match("^([^%-]+)") or charKey) or nil
            for _, h in ipairs(data.history) do
                if type(h) == "table" and type(h.time) == "number" then
                    local key
                    for k, entry in pairs(learned) do
                        if type(entry) == "table" and entry.name == h.name then
                            key = k
                        end
                    end
                    local record = ConvertMatch({
                        time = h.time, char = id, bg = h.name, key = key, result = h.result,
                        cta = h.holiday and true or nil, gain = h.gain, capped = h.capped, migrated = true,
                    }, firstNames)
                    if record and not id and first then
                        record.char = "rpf:" .. first -- no number yet: the first name of the key
                    end
                    list[#list + 1] = record
                end
            end
        end
    end
    return list
end

local function MergeWeeks(source)
    local db = ns.db
    local count = 0
    for key, week in pairs(type(source.weeks) == "table" and source.weeks or {}) do
        key = tonumber(key)
        if key and type(week) == "table" then
            count = count + 1
            local target = db.weeks[key]
            if type(target) ~= "table" then
                target = {}
                db.weeks[key] = target
            end
            for _, field in ipairs({ "season", "seasonWeek", "capRank", "capTotal" }) do
                if target[field] == nil and type(week[field]) == "number" then
                    target[field] = week[field]
                end
            end
            if type(week.firstSeen) == "number" and (not target.firstSeen or week.firstSeen < target.firstSeen) then
                target.firstSeen = week.firstSeen
            end
            if type(week.lastSeen) == "number" and (not target.lastSeen or week.lastSeen > target.lastSeen) then
                target.lastSeen = week.lastSeen
            end
            for _, field in ipairs({ "cta", "ctaSource", "gameFlags", "calendar" }) do
                if type(week[field]) == "string" then
                    for item in (week[field] .. ";"):gmatch("(.-);") do
                        target[field] = ns.AddToSet(target[field], item)
                    end
                end
            end
        end
    end
    -- The cap of the previous week, now that the weeks are known.
    for key, week in pairs(db.weeks) do
        local prev = type(key) == "number" and db.weeks[key - WEEK]
        if type(week) == "table" and not week.prevCapRank and type(prev) == "table" and prev.capRank then
            week.prevCapRank, week.prevCapTotal = prev.capRank, prev.capTotal
        end
    end
    return count
end

-- Matches, weeks, battleground names, the Call to Arms set by hand and the
-- date of /rpf forget.
function I.ImportRPF(source)
    local db = ns.db
    local firstNames = RpfFirstNames(source)
    for key, name in pairs(type(source.names) == "table" and source.names or {}) do
        if type(key) == "string" and not key:match("^name:") and ns.String(name)
            and type(db.bgNames[key]) ~= "string" then
            db.bgNames[key] = name
        end
    end

    local index = {}
    for _, m in ipairs(db.matches) do
        AddToIndex(index, m)
    end
    local candidates = {}
    for _, m in ipairs(type(source.matches) == "table" and source.matches or {}) do
        if type(m) == "table" and type(m.time) == "number" then
            candidates[#candidates + 1] = ConvertMatch(m, firstNames)
        end
    end
    for _, record in ipairs(HistoryMatches(source, firstNames)) do
        table.insert(candidates, record)
    end
    local added, duplicates = 0, 0
    for _, record in ipairs(candidates) do
        if IsDuplicate(index, record) then
            duplicates = duplicates + 1
        else
            AddToIndex(index, record)
            table.insert(db.matches, record)
            added = added + 1
        end
    end
    if added > 0 then
        table.sort(db.matches, function(a, b)
            return (a.time or 0) < (b.time or 0)
        end)
        -- 5,000 matches at most: the oldest go first.
        local matches, max = db.matches, ns.Matches.MAX_MATCHES
        local excess = #matches - max
        if excess > 0 then
            for i = 1, max do
                matches[i] = matches[i + excess]
            end
            for i = #matches, max + 1, -1 do
                matches[i] = nil
            end
        end
    end

    local weeks = MergeWeeks(source)
    local holiday = source.holiday
    if type(holiday) == "table" and type(holiday.expires) == "number" and holiday.expires > time()
        and not db.ctaOverride then
        if ns.String(holiday.name) then
            db.ctaOverride = { name = holiday.name, key = ns.BG.KeyForName(holiday.name), expires = holiday.expires }
        else
            db.ctaOverride = { none = true, expires = holiday.expires }
        end
    end
    if type(source.displayFrom) == "number" and source.displayFrom > (db.measuresFrom or 0) then
        db.measuresFrom = source.displayFrom
    end

    I.ResolvePending()
    local pending = I.UpdatePending()
    db.imports.rpf = { time = time(), version = AddonVersion("RankPointsForever"), dbVersion = tonumber(source.version),
        matches = added, duplicates = duplicates, weeks = weeks, pending = pending }
    ns.Stats.Invalidate()
    ns.Log("import", "Rank Points Forever: %d matches added, %d already there, %d weeks, %d waiting", added,
        duplicates, weeks, pending)
    return added, duplicates, weeks, pending
end

---------------------------------------------------------------------------
-- Running the import
---------------------------------------------------------------------------
-- manual: from the button of the options (both add-ons, even if already
-- imported). Returns the lines of the summary.
function I.Run(manual)
    local db = ns.db
    local lines = {}
    local hkf, rpf = Source("HonorableKillsForeverDB"), Source("RankPointsForeverDB")
    local didHkf, didRpf = false, false
    if hkf and (manual or not db.imports.hkf) then
        local characters, days = I.ImportHKF(hkf)
        table.insert(lines, L.IMPORT_HKF:format(characters, days))
        didHkf = true
    end
    if rpf and (manual or not db.imports.rpf) then
        local added, duplicates, weeks = I.ImportRPF(rpf)
        table.insert(lines, L.IMPORT_RPF:format(added, duplicates, weeks))
        I.PendingLines(lines)
        didRpf = true
    end
    if didRpf then
        table.insert(lines, L.IMPORT_ADVICE_RPF)
    end
    if didHkf then
        table.insert(lines, L.IMPORT_ADVICE_HKF)
    end
    if manual then
        if not hkf then
            table.insert(lines, L.IMPORT_HKF_MISSING)
        end
        if not rpf then
            table.insert(lines, L.IMPORT_RPF_MISSING)
        end
    end
    if didHkf or didRpf then
        ns.Fire("IMPORT_DONE")
        ns.Fire("MATCHES_CHANGED")
    end
    return lines, didHkf or didRpf
end

-- The button of the options: imports again and writes the summary.
function I.RunNow()
    local lines = I.Run(true)
    for _, line in ipairs(lines) do
        ns.Print(line)
    end
    return lines
end

-- State of each add-on for the options: loaded, data found, last import.
function I.Status(which)
    local addon = which == "hkf" and "HonorableKillsForever" or "RankPointsForever"
    local global = which == "hkf" and "HonorableKillsForeverDB" or "RankPointsForeverDB"
    local available = Source(global) ~= nil
    return {
        addon = addon,
        loaded = available or IsAddonLoaded(addon),
        available = available,
        imported = ns.db and ns.db.imports[which],
    }
end

-- "Rank Points Forever: taken on 12/08/2026 14:00 (matches: 13)", and true
-- if the data was taken.
function I.StateText(which)
    local imported = ns.db and ns.db.imports[which]
    imported = type(imported) == "table" and imported or nil
    local label = which == "hkf" and L.OPT_HKF_STATUS or L.OPT_RPF_STATUS
    if imported and imported.time then
        local count = which == "hkf" and L.CHAR_COUNT:format(imported.characters or 0)
            or L.HIST_COUNT:format(imported.matches or 0)
        return label:format(L.OPT_IMPORT_DONE:format(ns.FormatDate(imported.time, L.DATE_LONG), count)), true
    end
    return label:format(L.OPT_IMPORT_NEVER), false
end

-- The text of the options for an add-on: its state, and how to take its
-- data when it is not enabled.
function I.StatusText(which)
    local status = I.Status(which)
    local line = I.StateText(which)
    if not status.available then
        line = line .. "\n" .. (which == "hkf" and L.IMPORT_HKF_MISSING or L.IMPORT_RPF_MISSING)
    end
    return line
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
-- At the ADDON_LOADED of Battle Ledger Forever: the other add-ons are loaded.
ns.Listen("DB_READY", function()
    local lines, done = I.Run(false)
    if done then
        I.messages = lines
    end
    local hkf = Source("HonorableKillsForeverDB")
    if hkf and ns.db.imports.hkf then
        I.FillMissingKills(hkf)
    end
end)

-- Every first name, not only the character's: the one logging in can tell
-- apart the characters of a shared first name, and data taken by an older
-- version gets the newer rules. Kills.lua loads first: the character's
-- lifetime count is already saved.
ns.Listen("CHARACTER_READY", function()
    local moved = I.ResolvePending()
    if moved > 0 then
        table.insert(I.messages, L.IMPORT_LINKED:format(moved))
    end
end)

-- The summary is written once the chat is ready.
ns.Listen("ENTERING_WORLD", function()
    if #I.messages == 0 then
        return
    end
    local lines = I.messages
    I.messages = {}
    ns.After(3, function()
        for _, line in ipairs(lines) do
            ns.Print(line)
        end
    end)
end)
