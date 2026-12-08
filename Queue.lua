-- Battle Ledger Forever: queues and queue times ("temps de tag").
--
-- At each UPDATE_BATTLEFIELD_STATUS, every queue slot is compared with its
-- previous state:
--   none -> queued    start of the wait (queuedAt), battleground, faction, group
--   queued -> confirm the invitation (popAt): queue time = time waited given
--                     by the game, or popAt - queuedAt
--   confirm -> active the character entered: the queue is linked to the match
--   confirm -> none   invitation expired or declined
--   queued -> none    queue left
-- The game's queue functions were not verified on Forever: each one may be
-- missing or return something else, and the add-on then uses its own
-- timestamps. Queues in progress are saved in the character's record, so a
-- /reload or a reconnection while queued keeps them. Finished queues are
-- kept in a list of their own (3,000 at most), to count expired invitations
-- too.

local _, ns = ...

local Q = {}
ns.Queue = Q

local MAX_FINISHED = 3000
local DEFAULT_SLOTS = 3
local ENTER_LINK_DELAY = 180 -- seconds between entering and the match start
local EXPIRED_MARGIN = 3     -- an invitation gone within this many seconds of its end expired

Q.apiMissing = false
Q.diag = {} -- last values read, for /blf check

local function Diag(name, value)
    if ns.IsSecret(value) then
        Q.diag[name] = "secret"
    elseif value ~= nil then
        Q.diag[name] = tostring(value)
    end
end

local function SlotCount()
    local n = ns.PositiveNumber(ns.SafeCall(GetMaxBattlefieldID))
    Diag("GetMaxBattlefieldID", n)
    if not n then
        return DEFAULT_SLOTS
    end
    return math.min(math.floor(n), 6)
end

local function TimeWaited(slot)
    local ms = ns.SafeCall(GetBattlefieldTimeWaited, slot)
    Diag("GetBattlefieldTimeWaited", ms)
    ms = ns.NonNegative(ms)
    if ms and ms > 0 then
        return ms / 1000
    end
    return nil
end

local function EstimatedWait(slot)
    local ms = ns.SafeCall(GetBattlefieldEstimatedWaitTime, slot)
    Diag("GetBattlefieldEstimatedWaitTime", ms)
    ms = ns.PositiveNumber(ms)
    return ms and ms / 1000 or nil
end

local function PortExpiration(slot)
    local s = ns.SafeCall(GetBattlefieldPortExpiration, slot)
    Diag("GetBattlefieldPortExpiration", s)
    return ns.NonNegative(s)
end

local function GroupSize()
    local n = ns.Number(ns.SafeCall(GetNumGroupMembers))
    if n and n > 0 then
        return math.floor(n)
    end
    return 1
end

-- Number of queues waiting or invited right now.
local function OpenQueues(data)
    local n = 0
    for _, q in pairs(data.queues or {}) do
        if q.status == "queued" or q.status == "confirm" then
            n = n + 1
        end
    end
    return n
end

-- Adds a queue to the list of finished queues, without the fields only
-- useful while it runs.
local function Finish(q, outcome)
    local db = ns.db
    q.outcome = outcome
    q.ended = time()
    local holiday = ns.BG.GetHoliday()
    local record = {
        char = ns.charKey, key = q.key, faction = q.faction, group = q.group, queuedAt = q.queuedAt,
        popAt = q.popAt, tag = q.tag, est = q.est, src = q.src, outcome = outcome, count = q.count,
        ended = q.ended, season = ns.CurrentSeason(),
        cta = (holiday ~= nil and q.key ~= nil and holiday.key == q.key) or nil,
    }
    q.record = nil
    table.insert(db.queues, record)
    while #db.queues > MAX_FINISHED do
        table.remove(db.queues, 1)
    end
    ns.Log("queue", "%s: %s, waited %s s, source %s", outcome, ns.BG.Name(q.key or "?"),
        q.tag and math.floor(q.tag) or (q.queuedAt and (time() - q.queuedAt)) or "?", q.src or "-")
    return record
end

-- The invitation: queue time from the game if it says, else from the
-- add-on's own timestamps.
local function Pop(data, slot, q, now)
    q.status = "confirm"
    q.popAt = now
    local waited = TimeWaited(slot)
    if waited then
        q.tag, q.src = waited, "game"
    elseif q.queuedAt then
        q.tag, q.src = math.max(now - q.queuedAt, 0), "addon"
    end
    local expiration = PortExpiration(slot)
    if expiration and expiration > 0 then
        q.expiresAt = now + expiration
    end
    q.count = OpenQueues(data)
    ns.Log("queue", "invitation slot %d: %s after %s s (%s), %d queue(s) open", slot, ns.BG.Name(q.key or "?"),
        q.tag and math.floor(q.tag) or "?", q.src or "-", q.count)
    ns.Fire("QUEUE_POP", slot, q)
end

local function NewQueue(slot, mapName, now, asGroup)
    local waited = TimeWaited(slot)
    local name = ns.String(mapName)
    local q = {
        status = "queued",
        name = name,
        key = name and ns.BG.ResolveKey(nil, name) or nil,
        queuedAt = now - (waited or 0),
        faction = ns.PlayerFaction(),
        level = ns.PlayerLevel(),
        group = GroupSize(),
        est = EstimatedWait(slot),
    }
    if ns.Bool(asGroup) ~= nil then
        q.asGroup = ns.Bool(asGroup) or nil
    end
    return q
end

-- Compares one slot with its previous state.
function Q.UpdateSlot(data, slot)
    local status, mapName, _, _, _, _, _, _, asGroup = ns.SafeCall(GetBattlefieldStatus, slot)
    Diag("GetBattlefieldStatus", status)
    status = ns.String(status)
    if not status then
        return -- hidden or missing: keep the last state, try again later
    end
    local queues = data.queues
    local q = queues[slot]
    local old = q and q.status or "none"
    local now = time()
    local name = ns.String(mapName)

    if status == old then
        if status == "queued" then
            q.est = EstimatedWait(slot) or q.est
            -- After a /reload, the game's count corrects the saved start.
            local waited = TimeWaited(slot)
            if waited and q.queuedAt and math.abs((now - waited) - q.queuedAt) > 5 then
                q.queuedAt = now - waited
            end
        elseif status == "confirm" then
            local expiration = PortExpiration(slot)
            if expiration and expiration > 0 then
                q.expiresAt = now + expiration
            end
        end
        return
    end

    if status == "queued" then
        if old == "confirm" and q then
            -- Back in the queue (another player declined): the wait goes on.
            q.status, q.popAt, q.tag, q.src, q.expiresAt = "queued", nil, nil, nil, nil
        else
            queues[slot] = NewQueue(slot, name, now, asGroup)
            ns.Log("queue", "queued slot %d: %s", slot, name or "?")
            ns.Fire("QUEUE_STARTED", slot, queues[slot])
        end
    elseif status == "confirm" then
        if not q or old == "none" or old == "error" or old == "active" then
            -- Missed the start (queued before the add-on was loaded).
            q = NewQueue(slot, name, now, asGroup)
            queues[slot] = q
        end
        if name then
            q.name = name
            q.key = ns.BG.ResolveKey(nil, name) or q.key
        end
        Pop(data, slot, q, now)
    elseif status == "active" then
        if q and (old == "queued" or old == "confirm") then
            if old == "queued" then
                Pop(data, slot, q, now) -- the invitation was not seen
            end
            q.status = "active"
            q.enteredAt = now
            q.record = Finish(q, "entered")
            data.entered = q
            ns.Fire("QUEUE_ENTERED", slot, q)
        else
            -- Already in the battleground (after a /reload): nothing to link.
            queues[slot] = { status = "active", name = name }
        end
    elseif status == "none" or status == "error" then
        if q then
            if old == "confirm" then
                local outcome = "declined"
                if status == "error" then
                    outcome = "error"
                elseif not q.expiresAt or now >= q.expiresAt - EXPIRED_MARGIN then
                    outcome = "expired"
                end
                Finish(q, outcome)
                ns.Fire("QUEUE_POP_ENDED", slot, q)
            elseif old == "queued" then
                Finish(q, status == "error" and "error" or "left")
                ns.Fire("QUEUE_ENDED", slot, q)
            end
        end
        queues[slot] = nil
    end
end

-- Reads every slot. Called at each UPDATE_BATTLEFIELD_STATUS, at login and
-- when a match starts.
function Q.Scan()
    local data = ns.Char()
    if not data then
        return
    end
    if type(data.queues) ~= "table" then
        data.queues = {}
    end
    if type(GetBattlefieldStatus) ~= "function" then
        Q.apiMissing = true
        return
    end
    Q.apiMissing = false
    for slot = 1, SlotCount() do
        Q.UpdateSlot(data, slot)
    end
    -- Saved slots beyond the game's count: ended while away.
    for slot, q in pairs(data.queues) do
        if type(slot) == "number" and slot > SlotCount() then
            if q.status == "queued" then
                Finish(q, "left")
            end
            data.queues[slot] = nil
        end
    end
end

-- The queue the character just entered the battleground from, taken once
-- by the match that starts. key: the battleground's instance key.
function Q.TakeEntered(key)
    local data = ns.Char()
    local q = data and data.entered
    if not q then
        return nil
    end
    data.entered = nil
    if not q.enteredAt or time() - q.enteredAt > ENTER_LINK_DELAY then
        return nil
    end
    -- The queue may have been for another name (random battleground): the
    -- finished record takes the battleground actually played.
    if key and q.record then
        q.record.key = key
    end
    return {
        tag = q.tag, src = q.src, est = q.est, count = q.count, group = q.group, asGroup = q.asGroup,
        requested = (q.key ~= key) and q.key or nil, queuedAt = q.queuedAt, popAt = q.popAt,
    }
end

-- Queues waiting or invited, for the windows: { slot, status, key, name, since, est, expiresAt }.
function Q.Current()
    local list = {}
    local data = ns.Char()
    for slot, q in pairs(data and data.queues or {}) do
        if q.status == "queued" or q.status == "confirm" then
            table.insert(list, {
                slot = slot, status = q.status, key = q.key, name = q.name or (q.key and ns.BG.Name(q.key)),
                since = q.queuedAt, popAt = q.popAt, est = q.est, expiresAt = q.expiresAt,
            })
        end
    end
    table.sort(list, function(a, b)
        return a.slot < b.slot
    end)
    return list
end

-- Seconds left before an invitation expires, read in the game; nil when
-- the game doesn't say (the alert then shows the time since the invitation).
function Q.SecondsLeft(slot)
    local data = ns.Char()
    local q = data and data.queues and data.queues[slot]
    if not q or q.status ~= "confirm" then
        return nil
    end
    local seconds = PortExpiration(slot)
    if seconds and seconds > 0 then
        q.expiresAt = time() + seconds
        return seconds
    end
    if q.expiresAt then
        return math.max(q.expiresAt - time(), 0)
    end
    return nil
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
ns.RegisterEvent("UPDATE_BATTLEFIELD_STATUS", function()
    Q.Scan()
    ns.Fire("QUEUE_CHANGED")
end)

ns.Listen("LOGIN", function()
    Q.Scan()
end)

ns.Listen("ENTERING_WORLD", function()
    Q.Scan()
end)
