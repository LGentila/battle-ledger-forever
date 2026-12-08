-- Secret values: a whole session (queue, match, every window, every
-- command) while the game hides one kind of value, then all of them. The
-- simulation raises an error as soon as a secret value is compared, added,
-- concatenated, shown or saved: no error means none was used.
local T, H = ...

local FLAGS = {
    "faction", "guid", "instance", "kills", "level", "name", "queue", "queueTime", "rank", "rankTotal", "reset",
    "score", "season",
}

local SCORE = {
    killingBlows = 4, deaths = 3, honorGained = 250, honorableKills = 31, damageDone = 61000, healingDone = 900,
}

-- Everything a player can do or open.
local function Session(w)
    local env = w.env
    env.CreateFrame("Frame", "PVPRankFrame", env.UIParent)
    env.CreateFrame("Frame", "CharacterFrameModeTabs", env.UIParent)
    w:Advance(5)
    w:Queue(1, "Warsong Gulch")
    w:Advance(45)
    w:QueuePop(1, { expiration = 40 })
    w:Run(3)
    w:QueueEnter(1, 489)
    w:Advance(600)
    w:Fire("PLAYER_PVP_KILLS_CHANGED")
    w:Advance(600)
    w:EndMatch(1, 1200, { points = 100, kills = 6, score = SCORE })
    w:Advance(20)
    w:LeaveBG()
    w:QueueClearActive()
    w:Advance(30)

    local UI = w.ns.UI
    w.ns.db.settings.counter.shown = true
    UI.UpdateCounter()
    for _, row in pairs(w.ns.db.settings.counter.rows) do
        T.ok(row ~= nil)
    end
    for _, id in ipairs({ "overview", "ranks", "battlegrounds", "history", "kills", "characters" }) do
        UI.ShowTab(id)
    end
    local history = UI.Page("history")
    if history.list.rows[1].item then
        w:Hover(history.list.rows[1])
    end
    w:Hover(UI.Page("kills").bars[30])
    w:Hover(env.BattleLedgerForeverMinimapButton)
    w:Advance(1)
    w:Hover(env.BattleLedgerForeverPvPButton)
    env.BattleLedgerForever_OnAddonCompartmentEnter("BattleLedgerForever", env.UIParent)
    UI.OpenOptions()
    for _, command in ipairs({ "stats", "log", "cta", "check", "export", "share" }) do
        w:Slash("/blf " .. command)
    end
    w:SaveVariables() -- fails if a secret value went into the saved variables
end

for _, flag in ipairs(FLAGS) do
    T.test("secret " .. flag .. ": a whole session without error", function()
        local w = H.World()
        w:SetSecret(flag, true)
        w:Login()
        Session(w)
        -- The values come back: nothing breaks either.
        w:SetSecret(flag, false)
        w:Fire("PLAYER_REGEN_ENABLED")
        w:Fire("UPDATE_FACTION")
        w:Advance(2)
        w.ns.UI.Refresh()
        w:SaveVariables()
    end)
end

T.test("every value secret at once, from the login", function()
    local w = H.World()
    for _, flag in ipairs(FLAGS) do
        w:SetSecret(flag, true)
    end
    w:Login()
    Session(w)
    for _, m in ipairs(w.ns.db.matches) do
        T.ok(m.gain == nil or type(m.gain) == "number", "nothing invented")
    end
    for _, flag in ipairs(FLAGS) do
        w:SetSecret(flag, false)
    end
    w:Fire("PLAYER_REGEN_ENABLED")
    w:Advance(2)
    T.ok(w.ns.charKey, "the character is known once its name can be read")
    Session(w)
end)

T.test("hidden rank during the match: the match is kept, the points are not invented", function()
    local w = H.LoggedIn()
    w:Advance(5)
    w:EnterBG("Warsong Gulch", 489)
    w:Advance(600)
    w:SetSecret("rank", true)
    w:SetSecret("rankTotal", true)
    w:Advance(600)
    w:EndMatch(1, 1200, { points = 100 })
    w:Advance(20)
    w:LeaveBG()
    w:Advance(60)
    local m = w.ns.db.matches[#w.ns.db.matches]
    T.ok(m, "recorded")
    T.eq(m.result, "win")
    T.ok(m.gain == nil or m.gain == 100, "unknown or right, never invented")
    w.ns.UI.ShowTab("ranks")
    T.contains(w:VisibleText(w.ns.UI.frame), "hidden by the game")
end)

T.test("hidden counts of kills: the counter and the chart keep the last values", function()
    local w = H.LoggedIn()
    w.ns.db.settings.counter.shown = true
    w.ns.UI.UpdateCounter()
    w:SetSecret("kills", true)
    w:Fire("PLAYER_PVP_KILLS_CHANGED")
    w:Advance(1)
    T.contains(w:VisibleText(w.env.BattleLedgerForeverCounter), "1,200")
    w.ns.UI.ShowTab("kills")
    T.contains(w:VisibleText(w.ns.UI.Page("kills")), "1,200")
end)
