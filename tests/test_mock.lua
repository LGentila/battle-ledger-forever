-- The simulation itself: if it lies, every other test lies.
local T, H = ...
local Mock = H.Mock

T.test("secret values cannot be used", function()
    local s = Mock.Secret(5)
    T.ok(Mock.IsSecret(s))
    T.no(Mock.IsSecret(5))
    T.raises(function() return s + 1 end, "secret")
    T.raises(function() return s .. "x" end, "secret")
    T.raises(function() return tostring(s) end, "secret")
    T.raises(function() return s.field end, "secret")
    T.raises(function() return s < 3 end)
end)

T.test("timers run in order, tickers repeat and stop", function()
    local w = H.World()
    local env = w.env
    local order = {}
    env.C_Timer.After(5, function() table.insert(order, "b") end)
    env.C_Timer.After(1, function() table.insert(order, "a") end)
    local ticks = 0
    local ticker = env.C_Timer.NewTicker(2, function() ticks = ticks + 1 end)
    local once = 0
    env.C_Timer.NewTimer(3, function() once = once + 1 end)
    w:Advance(6)
    T.eq(table.concat(order, ","), "a,b")
    T.eq(ticks, 3)
    T.eq(once, 1)
    ticker:Cancel()
    w:Advance(10)
    T.eq(ticks, 3, "a cancelled ticker stops")
    T.eq(once, 1, "a timer runs once")
    local limited = 0
    env.C_Timer.NewTicker(1, function() limited = limited + 1 end, 2)
    w:Advance(5)
    T.eq(limited, 2, "a ticker with iterations stops by itself")
end)

T.test("an error in a timer goes to the error handler", function()
    local w = H.World()
    w.allowErrors = true
    w.env.C_Timer.After(1, function() error("boom") end)
    local ran = false
    w.env.C_Timer.After(2, function() ran = true end)
    w:Advance(3)
    T.eq(#w.errors, 1)
    T.contains(w.errors[1], "boom")
    T.ok(ran, "the next timers still run")
end)

T.test("the computer clock does not depend on the machine's time zone", function()
    local w = H.World()
    local env = w.env
    T.eq(env.date("%Y-%m-%d %H:%M", Mock.DEFAULT_NOW), "2026-12-08 14:00")
    T.eq(env.time({ year = 2026, month = 12, day = 8, hour = 14 }), Mock.DEFAULT_NOW)
    T.eq(env.time({ year = 2026, month = 12, day = 39, hour = 14 }), Mock.DEFAULT_NOW + 31 * 86400,
        "days out of range are carried over")
    w.state.tzOffset = 3600
    T.eq(env.date("%H:%M", Mock.DEFAULT_NOW), "15:00")
    T.eq(env.time({ year = 2026, month = 12, day = 8, hour = 15 }), Mock.DEFAULT_NOW)
    local t = env.date("*t")
    T.eq(t.hour, 15)
end)

T.test("daily and weekly resets of the simulated server", function()
    local w = H.World()
    -- Tuesday 14:00, resets at 07:00, weekly on Wednesday.
    T.eq(w:SecondsUntilDailyReset(), 17 * 3600)
    T.eq(w:SecondsUntilWeeklyReset(), 17 * 3600)
    w:Advance(17 * 3600 + 60) -- Wednesday 07:01
    T.eq(w:SecondsUntilDailyReset(), 24 * 3600 - 60)
    T.eq(w:SecondsUntilWeeklyReset(), 7 * 24 * 3600 - 60)
end)

T.test("rank info follows the rank table", function()
    local w = H.World()
    w.state.rank.total = 2000
    local rank, earned, threshold = w:RankInfo()
    T.eq(rank, 2)
    T.eq(earned, 350)
    T.eq(threshold, 1050)
    w.state.rank.total = 24750
    local _
    rank, _, threshold = w:RankInfo()
    T.eq(rank, 14)
    T.eq(threshold, 0)
end)

T.test("saved variables must survive a save", function()
    T.raises(function() Mock.DeepCopy({ f = function() end }) end, "function")
    T.raises(function() Mock.DeepCopy({ s = Mock.Secret(1) }) end, "userdata")
    local t = {}
    t.self = t
    T.raises(function() Mock.DeepCopy(t) end, "cycle")
    T.raises(function() Mock.DeepCopy({ n = 0 / 0 }) end, "invalid number")
    local copy = Mock.DeepCopy({ a = { 1, 2, { b = "x" } }, c = true })
    T.ok(Mock.DeepEqual(copy, { a = { 1, 2, { b = "x" } }, c = true }))
end)

T.test("only the templates verified on Forever are accepted", function()
    local w = H.World()
    local env = w.env
    T.ok(env.CreateFrame("Frame", nil, env.UIParent, "BackdropTemplate"))
    T.ok(env.CreateFrame("Button", nil, env.UIParent, "UIPanelButtonTemplate"))
    T.raises(function() env.CreateFrame("Frame", nil, env.UIParent, "TooltipBorderedFrameTemplate") end, "not verified")
    local f = env.CreateFrame("Frame", nil, env.UIParent)
    T.raises(function() f:SetSomethingThatDoesNotExist() end)
    local fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    T.raises(function() fs:SetText(Mock.Secret("x")) end, "secret")
    T.raises(function() fs:SetText({}) end)
end)

T.test("events reach only the frames registered for them", function()
    local w = H.World()
    local env = w.env
    local got = {}
    local f = env.CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function(_, event) table.insert(got, event) end)
    w:Fire("PLAYER_LOGIN")
    w:Fire("PLAYER_LOGOUT")
    T.eq(table.concat(got, ","), "PLAYER_LOGIN")
    f:UnregisterEvent("PLAYER_LOGIN")
    w:Fire("PLAYER_LOGIN")
    T.eq(#got, 1)
end)

T.test("a queue goes through its states", function()
    local w = H.World()
    local env = w.env
    w:Queue(1, "Warsong Gulch", { waited = 30 })
    T.eq(env.GetBattlefieldStatus(1), "queued")
    w:Advance(60)
    T.eq(env.GetBattlefieldTimeWaited(1), 90000)
    w:QueuePop(1, { expiration = 40 })
    T.eq(env.GetBattlefieldStatus(1), "confirm")
    w:Advance(10)
    T.eq(env.GetBattlefieldPortExpiration(1), 30)
    T.eq(env.GetBattlefieldTimeWaited(1), 90000, "the wait stops at the invitation")
end)

T.test("the game's window templates: children, tabs, menus, and noTemplates", function()
    local w = H.World()
    local env = w.env
    local f = env.CreateFrame("Frame", "TestFrame", env.UIParent, "ButtonFrameTemplate")
    T.ok(f.CloseButton and f.Inset and f.TitleContainer.TitleText)
    f:SetTitle("Title")
    T.contains(w:VisibleText(f), "Title")
    w:Click(f.CloseButton)
    T.no(f:IsShown(), "the close button hides its window")
    T.ok(env.C_XMLUtil.GetTemplateInfo("InsetFrameTemplate"))
    T.eq(env.C_XMLUtil.GetTemplateInfo("NoSuchTemplate"), nil)

    local tabs = {}
    for i = 1, 2 do
        tabs[i] = env.CreateFrame("Button", "TestFrameTab" .. i, f, "PanelTabButtonTemplate")
        tabs[i]:SetText("Tab " .. i)
    end
    env.PanelTemplates_SetNumTabs(f, 2)
    env.PanelTemplates_SetTab(f, 2)
    T.no(tabs[2]:IsEnabled(), "the selected tab cannot be clicked")
    T.ok(tabs[1]:IsEnabled())

    local dropdown = env.CreateFrame("DropdownButton", nil, f, "WowStyle1DropdownTemplate")
    local value = "a"
    dropdown:SetupMenu(function(_, root)
        root:CreateRadio("Choice A", function(v) return value == v end, function(v) value = v end, "a")
        root:CreateRadio("Choice B", function(v) return value == v end, function(v) value = v end, "b")
    end)
    T.eq(dropdown.Text:GetText(), "Choice A")
    T.eq(table.concat(w:MenuItems(dropdown), ","), "Choice A,Choice B")
    w:PickMenuItem("Choice B", dropdown)
    T.eq(value, "b")
    T.eq(dropdown.Text:GetText(), "Choice B", "the dropdown shows the new choice")

    local picked
    env.MenuUtil.CreateContextMenu(f, function(_, root)
        root:CreateTitle("Menu")
        root:CreateButton("Do it", function() picked = true end)
    end)
    T.eq(table.concat(w:MenuItems(), ","), "Menu,Do it")
    w:PickMenuItem("Do it")
    T.ok(picked)

    local old = H.World({ noTemplates = true })
    T.raises(function()
        old.env.CreateFrame("Frame", nil, old.env.UIParent, "ButtonFrameTemplate")
    end, "Couldn't find inherited node")
    T.raises(function()
        old.env.CreateFrame("DropdownButton", nil, old.env.UIParent)
    end, "Unknown frame type")
    T.eq(old.env.C_XMLUtil.GetTemplateInfo("ButtonFrameTemplate"), nil)
    T.eq(old.env.MenuUtil, nil)
    T.eq(old.env.PanelTemplates_SetTab, nil)
    T.ok(old.env.CreateFrame("Button", nil, old.env.UIParent, "UIPanelButtonTemplate"), "the old templates stay")
end)

T.test("the game's art: atlases, draw layers, and noAtlases", function()
    local w = H.World()
    local env = w.env
    local f = env.CreateFrame("Frame", nil, env.UIParent, "ButtonFrameTemplate")
    T.eq(f.Bg:GetTexture(), "Interface\\FrameGeneral\\UI-Background-Rock", "the template's grey rock")
    T.eq(select(2, f.Bg:GetDrawLayer()), -6)
    local info = env.C_Texture.GetAtlasInfo("UI-Character-Info-General-BG")
    T.ok(info and info.width > 0 and info.height > 0)
    T.eq(env.C_Texture.GetAtlasInfo("No-Such-Atlas"), nil)
    local tex = f:CreateTexture(nil, "BACKGROUND", nil, -7)
    T.eq(table.concat({ tex:GetDrawLayer() }, " "), "BACKGROUND -7")
    tex:SetAtlas("UI-Character-Info-General-BG")
    T.eq(tex:GetAtlas(), "UI-Character-Info-General-BG")
    tex:SetColorTexture(0.1, 0.2, 0.3)
    T.eq(tex:GetAtlas(), nil, "a color replaces the atlas")
    T.raises(function() tex:SetAtlas("No-Such-Atlas") end, "unknown atlas")
    T.raises(function() f:CreateTexture(nil, "BACKGROUND", nil, -9) end, "sublevel")
    T.raises(function() f:CreateTexture(nil, "BEHIND") end, "invalid draw layer")

    local old = H.World({ noAtlases = true })
    T.eq(old.env.C_Texture.GetAtlasInfo("UI-Character-Info-General-BG"), nil)
    local other = old.env.UIParent:CreateTexture()
    T.raises(function() other:SetAtlas("UI-Character-Info-General-BG") end, "unknown atlas")
end)
