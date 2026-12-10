-- Simulation of the World of Warcraft Forever API, for the automated tests.
--
-- Each test builds a "world": a game state (character, rank, battlegrounds,
-- queues, calendar...), a controllable clock with C_Timer, and a fresh global
-- environment in which the add-on files are loaded, in the order of the TOC.
-- The add-on only sees that environment, so tests never leak into each other.
--
-- Rules the simulation enforces, to catch mistakes before they reach the game:
--   * only the interface templates verified on Forever can be used; the
--     game's own frame, tab, inset and menu templates (checked in the game
--     on 2026-12-09) can be switched off with NewWorld{ noTemplates = true },
--     to test the drawing used when they are missing;
--   * only the game's art (atlases) listed below can be put on a texture,
--     after C_Texture.GetAtlasInfo has found it; NewWorld{ noAtlases = true }
--     removes it, to test the plain colors used when it is missing;
--   * a "secret" value raises an error when it is compared with a number,
--     added, concatenated, formatted, indexed or turned into a string;
--   * calling a frame method that does not exist raises an error;
--   * the saved variables must survive a save and reload (no functions, no
--     secret values, no frames inside them).

local Mock = {}

local unpack = unpack

---------------------------------------------------------------------------
-- Secret values
---------------------------------------------------------------------------
local secrets = setmetatable({}, { __mode = "k" })

local function SecretError()
    error("attempt to use a secret value", 2)
end

local SECRET_EVENTS = {
    "__index", "__newindex", "__call", "__concat", "__add", "__sub", "__mul", "__div",
    "__mod", "__pow", "__unm", "__len", "__eq", "__lt", "__le", "__tostring",
}

function Mock.Secret(value)
    local proxy = newproxy(true)
    local mt = getmetatable(proxy)
    for _, event in ipairs(SECRET_EVENTS) do
        mt[event] = SecretError
    end
    secrets[proxy] = value == nil and false or value
    return proxy
end

function Mock.IsSecret(value)
    return value ~= nil and type(value) == "userdata" and secrets[value] ~= nil
end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function DeepCopy(value, seen, path)
    path = path or "DB"
    local t = type(value)
    if t == "table" then
        seen = seen or {}
        if seen[value] then
            error("saved variables contain a cycle at " .. path)
        end
        seen[value] = true
        local copy = {}
        for k, v in pairs(value) do
            local kt = type(k)
            if kt ~= "string" and kt ~= "number" and kt ~= "boolean" then
                error("saved variables contain a key of type " .. kt .. " at " .. path)
            end
            copy[k] = DeepCopy(v, seen, path .. "." .. tostring(k))
        end
        seen[value] = nil
        return copy
    elseif t == "string" or t == "number" or t == "boolean" or t == "nil" then
        if t == "number" and (value ~= value or value == math.huge or value == -math.huge) then
            error("saved variables contain an invalid number at " .. path)
        end
        return value
    end
    error("saved variables contain a value of type " .. t .. " at " .. path)
end
Mock.DeepCopy = DeepCopy

local function DeepEqual(a, b)
    if type(a) ~= type(b) then
        return false
    end
    if type(a) ~= "table" then
        return a == b
    end
    for k, v in pairs(a) do
        if not DeepEqual(v, b[k]) then
            return false
        end
    end
    for k in pairs(b) do
        if a[k] == nil then
            return false
        end
    end
    return true
end
Mock.DeepEqual = DeepEqual

local function CheckText(value, what)
    if value == nil then
        return
    end
    local t = type(value)
    if t ~= "string" and t ~= "number" then
        if Mock.IsSecret(value) then
            error(what .. ": secret value passed as text", 3)
        end
        error(what .. ": text of type " .. t, 3)
    end
end

-- Lua patterns of the calendar dates used by the simulation.
-- Seconds since 1970 of a UTC date table (os.time works in the machine's
-- time zone). Fields out of range are carried over, like os.time does.
local function DaysFromCivil(y, m, d)
    if m <= 2 then
        y = y - 1
    end
    local era = math.floor(y / 400)
    local yoe = y - era * 400
    local mp = (m + 9) % 12
    local doy = math.floor((153 * mp + 2) / 5) + d - 1
    local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
    return era * 146097 + doe - 719468
end

local function TimeGM(t)
    local year, month = t.year, t.month or 1
    year = year + math.floor((month - 1) / 12)
    month = (month - 1) % 12 + 1
    local days = DaysFromCivil(year, month, 1) + (t.day or 1) - 1
    return days * 86400 + (t.hour or 12) * 3600 + (t.min or 0) * 60 + (t.sec or 0)
end
Mock.TimeGM = TimeGM

local function DateKey(y, m, d)
    return string.format("%04d-%02d-%02d", y, m, d)
end

---------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------
local VALID_POINTS = {
    TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true, RIGHT = true,
    BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}

local VALID_LAYERS = {
    BACKGROUND = true, BORDER = true, ARTWORK = true, OVERLAY = true, HIGHLIGHT = true,
}

local VALID_TEMPLATES = {
    BackdropTemplate = true,
    UIPanelButtonTemplate = true,
    UICheckButtonTemplate = true,
    UIPanelScrollFrameTemplate = true,
    UIPanelCloseButton = true,
    ButtonFrameTemplate = true,
    InsetFrameTemplate = true,
    PanelTabButtonTemplate = true,
    UIDropDownMenuTemplate = true,
    WowStyle1DropdownTemplate = true,
}

-- The templates of the game's own windows: switched off by noTemplates.
local GAME_TEMPLATES = {
    ButtonFrameTemplate = true,
    InsetFrameTemplate = true,
    PanelTabButtonTemplate = true,
    UIDropDownMenuTemplate = true,
    WowStyle1DropdownTemplate = true,
}
Mock.GAME_TEMPLATES = GAME_TEMPLATES

-- The game's art the add-on uses, by atlas name, as C_Texture.GetAtlasInfo
-- gives it. Taken from the game's code (Forever's character window); the
-- sizes are made up, the add-on does not read them.
local ATLASES = {
    ["UI-Character-Info-General-BG"] = { width = 398, height = 466 },
}
Mock.ATLASES = ATLASES

local function AtlasInfo(world, name)
    local atlas = type(name) == "string" and not world.state.noAtlases and ATLASES[name]
    if not atlas then
        return nil
    end
    return {
        elementName = name, width = atlas.width, height = atlas.height,
        leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1,
        tilesHorizontally = false, tilesVertically = false, file = 1234567,
    }
end

local VALID_SCRIPTS = {
    OnEvent = true, OnUpdate = true, OnShow = true, OnHide = true, OnEnter = true, OnLeave = true,
    OnMouseDown = true, OnMouseUp = true, OnMouseWheel = true, OnDragStart = true, OnDragStop = true,
    OnSizeChanged = true, OnKeyDown = true, OnKeyUp = true, OnReceiveDrag = true,
    -- Buttons
    OnClick = true, PreClick = true, PostClick = true, OnDoubleClick = true,
    -- Edit boxes
    OnTextChanged = true, OnEscapePressed = true, OnEnterPressed = true, OnEditFocusGained = true,
    OnEditFocusLost = true, OnTabPressed = true, OnChar = true, OnCursorChanged = true,
    -- Sliders and scroll frames
    OnValueChanged = true, OnMinMaxChanged = true, OnVerticalScroll = true, OnScrollRangeChanged = true,
}

local Methods = {}

local function Define(kind, parentKind, methods)
    local m = {}
    if parentKind then
        for k, f in pairs(Methods[parentKind]) do
            m[k] = f
        end
    end
    for k, f in pairs(methods) do
        m[k] = f
    end
    Methods[kind] = m
end

local function ResolveFrame(world, value)
    if type(value) == "string" then
        return world.env[value]
    end
    return value
end

-- Region: what textures, font strings and frames share.
Define("Region", nil, {
    GetName = function(self) return self.__name end,
    GetDebugName = function(self) return self.__name or self.__type end,
    GetObjectType = function(self) return self.__type end,
    IsObjectType = function(self, t)
        if t == self.__type then
            return true
        end
        local frameTypes = { Button = true, CheckButton = true, EditBox = true, ScrollFrame = true,
            Slider = true, StatusBar = true, Frame = true, GameTooltip = true, DropdownButton = true }
        return t == "Frame" and frameTypes[self.__type] == true
    end,
    GetParent = function(self) return self.__parent end,
    SetPoint = function(self, point, relativeTo, relativePoint, x, y)
        assert(VALID_POINTS[point], "SetPoint: invalid point " .. tostring(point))
        if type(relativeTo) == "number" then
            x, y, relativeTo, relativePoint = relativeTo, relativePoint, nil, nil
        end
        if relativeTo ~= nil then
            relativeTo = ResolveFrame(self.__world, relativeTo)
            assert(type(relativeTo) == "table", "SetPoint: invalid relative frame")
        end
        if relativePoint ~= nil and type(relativePoint) ~= "number" then
            assert(VALID_POINTS[relativePoint], "SetPoint: invalid relative point " .. tostring(relativePoint))
        end
        if x ~= nil then
            assert(type(x) == "number", "SetPoint: x must be a number")
        end
        if y ~= nil then
            assert(type(y) == "number", "SetPoint: y must be a number")
        end
        table.insert(self.__points, { point, relativeTo, relativePoint, x or 0, y or 0 })
    end,
    ClearAllPoints = function(self) self.__points = {} end,
    SetAllPoints = function(self, rel) self.__points = { { "TOPLEFT", rel }, { "BOTTOMRIGHT", rel } } end,
    GetPoint = function(self, i)
        local p = self.__points[i or 1]
        if p then
            return p[1], p[2], p[3], p[4], p[5]
        end
    end,
    GetNumPoints = function(self) return #self.__points end,
    SetSize = function(self, w, h)
        assert(type(w) == "number" and type(h) == "number", "SetSize: numbers expected")
        self.__w, self.__h = w, h
    end,
    SetWidth = function(self, w) assert(type(w) == "number", "SetWidth: number expected"); self.__w = w end,
    SetHeight = function(self, h) assert(type(h) == "number", "SetHeight: number expected"); self.__h = h end,
    GetWidth = function(self) return self.__w end,
    GetHeight = function(self) return self.__h end,
    GetSize = function(self) return self.__w, self.__h end,
    GetLeft = function(self) return self.__x or 100 end,
    GetRight = function(self) return (self.__x or 100) + self.__w end,
    GetTop = function(self) return self.__y or 600 end,
    GetBottom = function(self) return (self.__y or 600) - self.__h end,
    GetCenter = function(self)
        return (self.__x or 100) + self.__w / 2, (self.__y or 600) - self.__h / 2
    end,
    GetRect = function(self)
        return self.__x or 100, (self.__y or 600) - self.__h, self.__w, self.__h
    end,
    GetScale = function(self) return self.__scale end,
    SetScale = function(self, s) self.__scale = s end,
    GetEffectiveScale = function(self) return self.__scale end,
    SetAlpha = function(self, a) self.__alpha = a end,
    GetAlpha = function(self) return self.__alpha end,
    SetIgnoreParentAlpha = function() end,
    IsShown = function(self) return self.__shown end,
    IsVisible = function(self)
        local f = self
        while f do
            if not f.__shown then
                return false
            end
            f = f.__parent
        end
        return true
    end,
    Show = function(self) self:__SetShown(true) end,
    Hide = function(self) self:__SetShown(false) end,
    SetShown = function(self, shown) self:__SetShown(shown and true or false) end,
    __SetShown = function(self, shown)
        if self.__shown == shown then
            return
        end
        local parentVisible = not self.__parent or self.__parent:IsVisible()
        self.__shown = shown
        if parentVisible then
            self.__world:__FireVisibility(self, shown)
        end
    end,
    SetDrawLayer = function(self, layer, subLevel)
        assert(VALID_LAYERS[layer], "SetDrawLayer: invalid layer " .. tostring(layer))
        self.__layer, self.__subLevel = layer, subLevel or 0
    end,
    GetDrawLayer = function(self) return self.__layer or "ARTWORK", self.__subLevel or 0 end,
    IsMouseOver = function() return false end,
})

local function RegionChild(world, parent, kind, name, layer)
    assert(layer == nil or VALID_LAYERS[layer], "invalid draw layer " .. tostring(layer))
    local r = world:__NewObject(kind, name, parent)
    r.__layer = layer
    table.insert(parent.__regions, r)
    return r
end

Define("Texture", "Region", {
    SetTexture = function(self, texture)
        local t = type(texture)
        assert(texture == nil or t == "string" or t == "number", "SetTexture: invalid texture")
        self.__texture = texture
        self.__color, self.__atlas = nil, nil
    end,
    GetTexture = function(self) return self.__texture end,
    SetColorTexture = function(self, r, g, b, a)
        assert(type(r) == "number" and type(g) == "number" and type(b) == "number", "SetColorTexture: numbers expected")
        self.__color = { r, g, b, a or 1 }
        self.__texture, self.__atlas = nil, nil
    end,
    -- The game draws nothing for an atlas it does not have: an error here, so
    -- the add-on has to ask C_Texture.GetAtlasInfo first.
    SetAtlas = function(self, atlas, useAtlasSize)
        assert(type(atlas) == "string", "SetAtlas: atlas name expected")
        local info = AtlasInfo(self.__world, atlas)
        assert(info, "SetAtlas: unknown atlas " .. atlas)
        self.__atlas = atlas
        self.__texture, self.__color = nil, nil
        if useAtlasSize then
            self:SetSize(info.width, info.height)
        end
    end,
    GetAtlas = function(self) return self.__atlas end,
    SetTexCoord = function() end,
    SetVertexColor = function(self, r, g, b, a) self.__vertex = { r, g, b, a or 1 } end,
    GetVertexColor = function(self)
        local c = self.__vertex or { 1, 1, 1, 1 }
        return c[1], c[2], c[3], c[4]
    end,
    SetDesaturated = function() end,
    SetBlendMode = function() end,
    SetRotation = function() end,
    SetHorizTile = function() end,
    SetVertTile = function() end,
    SetSnapToPixelGrid = function() end,
    SetTexelSnappingBias = function() end,
})

Define("FontString", "Region", {
    SetText = function(self, text)
        CheckText(text, "FontString:SetText")
        self.__text = text ~= nil and tostring(text) or nil
    end,
    GetText = function(self) return self.__text end,
    SetFormattedText = function(self, fmt, ...)
        CheckText(fmt, "FontString:SetFormattedText")
        for i = 1, select("#", ...) do
            CheckText((select(i, ...)), "FontString:SetFormattedText")
        end
        self.__text = string.format(fmt, ...)
    end,
    SetTextColor = function(self, r, g, b, a)
        assert(type(r) == "number" and type(g) == "number" and type(b) == "number", "SetTextColor: numbers expected")
        self.__textColor = { r, g, b, a or 1 }
    end,
    GetTextColor = function(self)
        local c = self.__textColor or { 1, 1, 1, 1 }
        return c[1], c[2], c[3], c[4]
    end,
    SetFont = function() return true end,
    GetFont = function() return "Fonts\\FRIZQT__.TTF", 12, "" end,
    SetFontObject = function(self, font) self.__font = font end,
    GetFontObject = function(self) return self.__font end,
    SetJustifyH = function(self, j)
        assert(j == "LEFT" or j == "CENTER" or j == "RIGHT", "SetJustifyH: invalid value")
    end,
    SetJustifyV = function(self, j)
        assert(j == "TOP" or j == "MIDDLE" or j == "BOTTOM", "SetJustifyV: invalid value")
    end,
    SetWordWrap = function() end,
    CanWordWrap = function() return true end,
    SetNonSpaceWrap = function() end,
    SetMaxLines = function() end,
    SetIndentedWordWrap = function() end,
    SetSpacing = function() end,
    SetShadowColor = function() end,
    SetShadowOffset = function() end,
    GetStringWidth = function(self) return #(self.__text or "") * 6 end,
    GetUnboundedStringWidth = function(self) return #(self.__text or "") * 6 end,
    GetStringHeight = function() return 12 end,
    GetNumLines = function() return 1 end,
    IsTruncated = function() return false end,
})

Define("Frame", "Region", {
    SetParent = function(self, parent)
        parent = ResolveFrame(self.__world, parent)
        if self.__parent then
            for i, child in ipairs(self.__parent.__children) do
                if child == self then
                    table.remove(self.__parent.__children, i)
                    break
                end
            end
        end
        self.__parent = parent
        if parent then
            table.insert(parent.__children, self)
        end
    end,
    CreateTexture = function(self, name, layer, template, subLevel)
        assert(template == nil, "CreateTexture: no texture template is simulated")
        assert(subLevel == nil or (type(subLevel) == "number" and subLevel >= -8 and subLevel <= 7),
            "CreateTexture: sublevel out of -8..7")
        local t = RegionChild(self.__world, self, "Texture", name, layer)
        t.__subLevel = subLevel or 0
        return t
    end,
    CreateFontString = function(self, name, layer, template)
        local fs = RegionChild(self.__world, self, "FontString", name, layer)
        fs.__font = template
        return fs
    end,
    SetScript = function(self, script, fn)
        assert(VALID_SCRIPTS[script], "SetScript: unknown script " .. tostring(script))
        assert(fn == nil or type(fn) == "function", "SetScript: function expected")
        self.__scripts[script] = fn
    end,
    GetScript = function(self, script) return self.__scripts[script] end,
    HasScript = function(_, script) return VALID_SCRIPTS[script] == true end,
    HookScript = function(self, script, fn)
        assert(VALID_SCRIPTS[script], "HookScript: unknown script " .. tostring(script))
        local old = self.__scripts[script]
        if old then
            self.__scripts[script] = function(...)
                old(...)
                fn(...)
            end
        else
            self.__scripts[script] = fn
        end
    end,
    RegisterEvent = function(self, event)
        assert(type(event) == "string", "RegisterEvent: string expected")
        if self.__world.unknownEvents[event] then
            error("Attempt to register unknown event \"" .. event .. "\"")
        end
        if not self.__events[event] then
            self.__events[event] = true
            self.__world:__Register(self, event)
        end
    end,
    RegisterUnitEvent = function(self, event) self:RegisterEvent(event) end,
    UnregisterEvent = function(self, event)
        self.__events[event] = nil
        self.__world:__Unregister(self, event)
    end,
    UnregisterAllEvents = function(self)
        for event in pairs(self.__events) do
            self.__world:__Unregister(self, event)
        end
        self.__events = {}
    end,
    IsEventRegistered = function(self, event) return self.__events[event] == true end,
    SetFrameStrata = function(self, s) self.__strata = s end,
    GetFrameStrata = function(self) return self.__strata end,
    SetFrameLevel = function(self, l)
        assert(type(l) == "number", "SetFrameLevel: number expected")
        self.__level = l
    end,
    GetFrameLevel = function(self) return self.__level end,
    SetFixedFrameStrata = function() end,
    SetFixedFrameLevel = function() end,
    SetToplevel = function() end,
    Raise = function() end,
    Lower = function() end,
    EnableMouse = function(self, on) self.__mouse = on and true or false end,
    IsMouseEnabled = function(self) return self.__mouse or false end,
    EnableMouseWheel = function(self, on) self.__wheel = on and true or false end,
    IsMouseWheelEnabled = function(self) return self.__wheel or false end,
    EnableKeyboard = function() end,
    SetPropagateKeyboardInput = function() end,
    SetMovable = function(self, on) self.__movable = on and true or false end,
    IsMovable = function(self) return self.__movable or false end,
    SetResizable = function() end,
    SetClampedToScreen = function() end,
    SetClampRectInsets = function() end,
    RegisterForDrag = function() end,
    StartMoving = function(self)
        assert(self.__movable, "StartMoving: frame is not movable")
        self.__moving = true
    end,
    StopMovingOrSizing = function(self) self.__moving = false end,
    SetUserPlaced = function() end,
    IsUserPlaced = function() return false end,
    SetDontSavePosition = function() end,
    SetHitRectInsets = function() end,
    SetClipsChildren = function() end,
    SetFlattensRenderLayers = function() end,
    GetChildren = function(self) return unpack(self.__children) end,
    GetNumChildren = function(self) return #self.__children end,
    GetRegions = function(self) return unpack(self.__regions) end,
    SetID = function(self, id) self.__id = id end,
    GetID = function(self) return self.__id or 0 end,
    SetAttribute = function(self, k, v) self.__attributes[k] = v end,
    GetAttribute = function(self, k) return self.__attributes[k] end,
})

local function BackdropMethods(o)
    o.SetBackdrop = function(self, backdrop)
        assert(backdrop == nil or type(backdrop) == "table", "SetBackdrop: table expected")
        self.__backdrop = backdrop
    end
    o.SetBackdropColor = function(self, r, g, b, a) self.__backdropColor = { r, g, b, a } end
    o.SetBackdropBorderColor = function(self, r, g, b, a) self.__borderColor = { r, g, b, a } end
    o.GetBackdropColor = function(self)
        local c = self.__backdropColor or { 0, 0, 0, 1 }
        return c[1], c[2], c[3], c[4]
    end
    o.ApplyBackdrop = function() end
end

Define("Button", "Frame", {
    SetText = function(self, text)
        CheckText(text, "Button:SetText")
        if not self.__fontString then
            self.__fontString = RegionChild(self.__world, self, "FontString", nil, "ARTWORK")
        end
        self.__fontString:SetText(text)
    end,
    GetText = function(self) return self.__fontString and self.__fontString:GetText() end,
    GetFontString = function(self) return self.__fontString end,
    SetFontString = function(self, fs) self.__fontString = fs end,
    GetTextWidth = function(self) return self.__fontString and self.__fontString:GetStringWidth() or 0 end,
    SetNormalFontObject = function() end,
    SetHighlightFontObject = function() end,
    SetDisabledFontObject = function() end,
    SetNormalTexture = function(self, t) self.__normal = t end,
    SetPushedTexture = function(self, t) self.__pushed = t end,
    SetHighlightTexture = function(self, t) self.__highlight = t end,
    SetDisabledTexture = function(self, t) self.__disabled = t end,
    GetNormalTexture = function(self) return self:__TextureFor("__normalTex") end,
    GetPushedTexture = function(self) return self:__TextureFor("__pushedTex") end,
    GetHighlightTexture = function(self) return self:__TextureFor("__highlightTex") end,
    GetDisabledTexture = function(self) return self:__TextureFor("__disabledTex") end,
    __TextureFor = function(self, key)
        if not self[key] then
            self[key] = RegionChild(self.__world, self, "Texture", nil, "ARTWORK")
        end
        return self[key]
    end,
    Enable = function(self) self.__enabled = true end,
    Disable = function(self) self.__enabled = false end,
    SetEnabled = function(self, on) self.__enabled = on and true or false end,
    IsEnabled = function(self) return self.__enabled end,
    RegisterForClicks = function() end,
    SetMotionScriptsWhileDisabled = function() end,
    LockHighlight = function() end,
    UnlockHighlight = function() end,
    SetButtonState = function() end,
    GetButtonState = function() return "NORMAL" end,
    SetPushedTextOffset = function() end,
    Click = function(self, button)
        if self.__enabled and self.__scripts.OnClick then
            self.__scripts.OnClick(self, button or "LeftButton", false)
        end
    end,
})

Define("CheckButton", "Button", {
    SetChecked = function(self, on) self.__checked = on and true or false end,
    GetChecked = function(self) return self.__checked or false end,
    SetCheckedTexture = function() end,
    SetDisabledCheckedTexture = function() end,
    GetCheckedTexture = function(self) return self:__TextureFor("__checkedTex") end,
    Click = function(self, button)
        if self.__enabled then
            self.__checked = not self.__checked
            if self.__scripts.OnClick then
                self.__scripts.OnClick(self, button or "LeftButton", false)
            end
        end
    end,
})

-- Menus of the game's menu system (the menus of WowStyle1DropdownTemplate
-- and MenuUtil.CreateContextMenu): a description is a list of elements.
-- The tests read and pick them with World:MenuItems and World:PickMenuItem.
local function NewMenuDescription()
    local root = { __items = {} }
    local function add(item)
        item.SetEnabled = function(self, on) self.enabled = on end
        item.SetTooltip = function(self, fn) self.tooltip = fn end
        item.SetResponse = function(self, response) self.response = response end
        table.insert(root.__items, item)
        return item
    end
    function root.CreateTitle(_, text)
        CheckText(text, "CreateTitle")
        return add({ kind = "title", text = text })
    end
    function root.CreateButton(_, text, callback, data)
        CheckText(text, "CreateButton")
        assert(callback == nil or type(callback) == "function", "CreateButton: function expected")
        return add({ kind = "button", text = text, callback = callback, data = data })
    end
    function root.CreateRadio(_, text, isSelected, setSelected, data)
        CheckText(text, "CreateRadio")
        assert(type(isSelected) == "function" and type(setSelected) == "function", "CreateRadio: functions expected")
        return add({ kind = "radio", text = text, isSelected = isSelected, setSelected = setSelected, data = data })
    end
    function root.CreateCheckbox(_, text, isSelected, setSelected, data)
        CheckText(text, "CreateCheckbox")
        assert(type(isSelected) == "function" and type(setSelected) == "function",
            "CreateCheckbox: functions expected")
        return add({ kind = "checkbox", text = text, isSelected = isSelected, setSelected = setSelected, data = data })
    end
    function root.CreateDivider()
        return add({ kind = "divider" })
    end
    function root.CreateSpacer()
        return add({ kind = "spacer" })
    end
    return root
end
Mock.NewMenuDescription = NewMenuDescription

-- The dropdown button of the game (frame type DropdownButton, with
-- WowStyle1DropdownTemplate): its text is the selected choice of its menu.
Define("DropdownButton", "Button", {
    SetupMenu = function(self, generator)
        assert(type(generator) == "function", "SetupMenu: function expected")
        self.__generator = generator
        self:GenerateMenu()
    end,
    GenerateMenu = function(self)
        if not self.__generator then
            return
        end
        local root = NewMenuDescription()
        self.__generator(self, root)
        self.__menu = root
        local text = self.__overrideText
        if not text then
            for _, item in ipairs(root.__items) do
                if (item.kind == "radio" or item.kind == "checkbox") and item.isSelected(item.data) then
                    text = item.text
                end
            end
        end
        if self.Text then
            self.Text:SetText(text or self.__defaultText)
        end
    end,
    SetDefaultText = function(self, text)
        CheckText(text, "SetDefaultText")
        self.__defaultText = text
    end,
    OverrideText = function(self, text)
        CheckText(text, "OverrideText")
        self.__overrideText = text
    end,
    IsMenuOpen = function() return false end,
    CloseMenu = function() end,
    SignalUpdate = function(self) self:GenerateMenu() end,
})

Define("EditBox", "Frame", {
    SetText = function(self, text)
        CheckText(text, "EditBox:SetText")
        self.__text = text ~= nil and tostring(text) or ""
        if self.__scripts.OnTextChanged then
            self.__scripts.OnTextChanged(self, false)
        end
    end,
    GetText = function(self) return self.__text or "" end,
    Insert = function(self, text) self.__text = (self.__text or "") .. text end,
    SetMultiLine = function() end,
    IsMultiLine = function() return true end,
    SetAutoFocus = function() end,
    SetFocus = function(self)
        self.__focus = true
        if self.__scripts.OnEditFocusGained then
            self.__scripts.OnEditFocusGained(self)
        end
    end,
    ClearFocus = function(self) self.__focus = false end,
    HasFocus = function(self) return self.__focus or false end,
    HighlightText = function(self) self.__highlighted = true end,
    SetMaxLetters = function() end,
    SetMaxBytes = function() end,
    SetNumeric = function() end,
    SetCursorPosition = function() end,
    GetCursorPosition = function() return 0 end,
    SetFontObject = function() end,
    SetFont = function() return true end,
    SetTextInsets = function() end,
    SetJustifyH = function() end,
    SetTextColor = function() end,
    GetNumLetters = function(self) return #(self.__text or "") end,
    SetCountInvisibleLetters = function() end,
    SetHistoryLines = function() end,
    SetSpacing = function() end,
    Enable = function(self) self.__enabled = true end,
    Disable = function(self) self.__enabled = false end,
    SetEnabled = function(self, on) self.__enabled = on and true or false end,
    -- Test helper: the player types or pastes text.
    __Type = function(self, text)
        self.__text = text
        if self.__scripts.OnTextChanged then
            self.__scripts.OnTextChanged(self, true)
        end
    end,
})

Define("ScrollFrame", "Frame", {
    SetScrollChild = function(self, child) self.__scrollChild = child end,
    GetScrollChild = function(self) return self.__scrollChild end,
    SetVerticalScroll = function(self, v) self.__vscroll = v end,
    GetVerticalScroll = function(self) return self.__vscroll or 0 end,
    GetVerticalScrollRange = function() return 0 end,
    SetHorizontalScroll = function() end,
    GetHorizontalScroll = function() return 0 end,
    UpdateScrollChildRect = function() end,
})

Define("Slider", "Frame", {
    SetMinMaxValues = function(self, lo, hi)
        assert(type(lo) == "number" and type(hi) == "number", "SetMinMaxValues: numbers expected")
        self.__min, self.__max = lo, hi
        if self.__value then
            self.__value = math.max(lo, math.min(hi, self.__value))
        end
    end,
    GetMinMaxValues = function(self) return self.__min or 0, self.__max or 0 end,
    SetValue = function(self, v)
        assert(type(v) == "number", "SetValue: number expected")
        v = math.max(self.__min or v, math.min(self.__max or v, v))
        local changed = v ~= self.__value
        self.__value = v
        if changed and self.__scripts.OnValueChanged then
            self.__scripts.OnValueChanged(self, v, false)
        end
    end,
    GetValue = function(self) return self.__value or 0 end,
    SetValueStep = function() end,
    GetValueStep = function() return 1 end,
    SetObeyStepOnDrag = function() end,
    SetStepsPerPage = function() end,
    SetOrientation = function() end,
    SetThumbTexture = function() end,
    GetThumbTexture = function(self) return RegionChild(self.__world, self, "Texture", nil, "ARTWORK") end,
    Enable = function(self) self.__enabled = true end,
    Disable = function(self) self.__enabled = false end,
    SetEnabled = function(self, on) self.__enabled = on and true or false end,
    IsEnabled = function(self) return self.__enabled end,
})

Define("StatusBar", "Frame", {
    SetMinMaxValues = function(self, lo, hi) self.__min, self.__max = lo, hi end,
    GetMinMaxValues = function(self) return self.__min or 0, self.__max or 1 end,
    SetValue = function(self, v) self.__value = v end,
    GetValue = function(self) return self.__value or 0 end,
    SetStatusBarTexture = function() end,
    GetStatusBarTexture = function(self) return RegionChild(self.__world, self, "Texture", nil, "ARTWORK") end,
    SetStatusBarColor = function() end,
    SetOrientation = function() end,
    SetReverseFill = function() end,
})

Define("GameTooltip", "Frame", {
    SetOwner = function(self, owner, anchor)
        self.__owner = owner
        self.__anchor = anchor
        self.__lines = {}
        self.__world.tooltip = { owner = owner, lines = self.__lines }
    end,
    GetOwner = function(self) return self.__owner end,
    IsOwned = function(self, f) return self.__owner == f end,
    ClearLines = function(self)
        self.__lines = {}
        self.__world.tooltip = { owner = self.__owner, lines = self.__lines }
    end,
    SetText = function(self, text)
        CheckText(text, "GameTooltip:SetText")
        self.__lines = { { left = text } }
        self.__world.tooltip = { owner = self.__owner, lines = self.__lines }
    end,
    AddLine = function(self, text)
        CheckText(text, "GameTooltip:AddLine")
        table.insert(self.__lines, { left = text })
    end,
    AddDoubleLine = function(self, left, right)
        CheckText(left, "GameTooltip:AddDoubleLine")
        CheckText(right, "GameTooltip:AddDoubleLine")
        table.insert(self.__lines, { left = left, right = right })
    end,
    NumLines = function(self) return #(self.__lines or {}) end,
    SetMinimumWidth = function() end,
    SetPadding = function() end,
})

---------------------------------------------------------------------------
-- The world
---------------------------------------------------------------------------
local World = {}
World.__index = World

-- Rank costs read in the game in November 2026 (specification, section 3.4).
local RANK_COSTS = { 750, 900, 1050, 1200, 1350, 1500, 1650, 1800, 1950, 2100, 2350, 2500, 2650, 3000 }

local function TotalForRank(rank)
    local total = 0
    for i = 1, math.min(rank, #RANK_COSTS) do
        total = total + RANK_COSTS[i]
    end
    return total
end
Mock.TotalForRank = TotalForRank

-- The default clock starts on Tuesday 2026-12-08 at 14:00 UTC, the day
-- before the weekly reset (Wednesday 07:00, server time = UTC here).
local DEFAULT_NOW = 1796738400
Mock.DEFAULT_NOW = DEFAULT_NOW

function Mock.NewWorld(opts)
    opts = opts or {}
    local world = setmetatable({}, World)
    world.now = opts.now or DEFAULT_NOW
    world.uptime = 1000
    world.timers = {}
    world.timerSeq = 0
    world.frames = {}
    world.registry = {}      -- event -> list of frames, in registration order
    world.chat = {}
    world.sounds = {}
    world.flashes = 0
    world.errors = {}
    world.addonMessages = {}
    world.unknownEvents = {}
    world.state = Mock.DefaultState(opts)
    world.saved = {}         -- saved variables between sessions
    world:__BuildEnv()
    return world
end

function Mock.DefaultState(opts)
    opts = opts or {}
    return {
        locale = opts.locale or "enUS",
        noTemplates = opts.noTemplates or nil,
        noAtlases = opts.noAtlases or nil,
        build = { version = "1.60.1", build = "64321", date = "Nov 20 2026", toc = 16001 },
        player = {
            name = "Testchar", surname = "Brightwood", class = "WARRIOR", classLocalized = "Warrior",
            classID = 1, faction = "Alliance", level = 47, guid = "Player-1234-00000001",
        },
        realm = "",
        secret = {},
        season = 1,
        rank = { total = 2000, maxLevel = 14, week = 2, capLevel = 6 },
        resetHour = 7,          -- daily and weekly resets, server time (UTC in the simulation)
        resetWeekday = 4,       -- Wednesday (os.date wday: 1 = Sunday)
        serverOffset = 0,
        instance = nil,
        zone = "Elwynn Forest",
        -- The game's list. Its identifiers may not be the instances': Darkspear
        -- Islands has 2900 here (invented), its instance is 2997.
        battlegrounds = {
            { name = "Warsong Gulch", mapID = 489, canEnter = true },
            { name = "Arathi Basin", mapID = 529, canEnter = true },
            { name = "Darkspear Islands", mapID = 2900, canEnter = true },
            { name = "Alterac Valley", mapID = 30, canEnter = false },
        },
        queues = {},
        maxQueues = 2,
        calendar = { loaded = false, delay = 2, autoLoad = true, events = {}, opened = false },
        pvp = { lifetime = 1200, today = 10, yesterday = 25, thisWeek = 60, lastWeek = 140, statistic = nil },
        score = nil,
        matchWinner = nil,
        battlefieldFaction = 1,
        groupSize = 0,
        inCombat = false,
        shift = false,
        cursor = { 1800, 950 },
        addons = {
            BattleLedgerForever = { title = "Battle Ledger Forever", version = "1.0.0", loaded = true },
        },
    }
end

-- The add-on's view of the clock and the game.
function World:__BuildEnv()
    local world = self
    local env = {}
    world.env = env
    for _, k in ipairs({
        "assert", "error", "ipairs", "next", "pairs", "pcall", "select", "tonumber", "tostring",
        "type", "unpack", "xpcall", "rawget", "rawset", "rawequal", "setmetatable", "getmetatable",
        "string", "table", "math", "coroutine", "loadstring", "newproxy",
    }) do
        env[k] = _G[k]
    end
    env._G = env
    -- WoW's global aliases.
    env.format = string.format
    env.strlower, env.strupper, env.strsub, env.strfind = string.lower, string.upper, string.sub, string.find
    env.strmatch, env.gsub, env.strlen, env.strrep, env.strbyte, env.strchar =
        string.match, string.gsub, string.len, string.rep, string.byte, string.char
    env.tinsert, env.tremove, env.tsort, env.tconcat = table.insert, table.remove, table.sort, table.concat
    env.floor, env.ceil, env.abs, env.min, env.max, env.random =
        math.floor, math.ceil, math.abs, math.min, math.max, math.random
    env.wipe = function(t)
        for k in pairs(t) do
            t[k] = nil
        end
        return t
    end
    env.strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
    -- The computer's clock: UTC plus state.tzOffset, whatever the time zone
    -- of the machine running the tests.
    env.date = function(fmt, t)
        if t ~= nil then
            assert(type(t) == "number", "date: number expected")
        end
        t = t or world.now
        fmt = fmt or "%c"
        if fmt:sub(1, 1) == "!" then
            return os.date(fmt, t)
        end
        return os.date("!" .. fmt, t + (world.state.tzOffset or 0))
    end
    env.time = function(t)
        if t ~= nil then
            assert(type(t) == "table", "time: table expected")
            return TimeGM(t) - (world.state.tzOffset or 0)
        end
        return world.now
    end
    env.GetTime = function() return world.uptime end
    env.C_Timer = {
        After = function(delay, fn)
            world:__AddTimer(delay, fn)
        end,
        NewTimer = function(delay, fn)
            return world:__NewTicker(delay, fn, 1)
        end,
        NewTicker = function(interval, fn, iterations)
            return world:__NewTicker(interval, fn, iterations)
        end,
    }
    env.GetServerTime = function() return world.now end
    env.debugprofilestop = function() return os.clock() * 1000 end
    env.geterrorhandler = function()
        return function(err)
            table.insert(world.errors, tostring(err))
        end
    end
    env.issecretvalue = function(v) return Mock.IsSecret(v) end
    env.canaccessvalue = function(v) return not Mock.IsSecret(v) end

    world:__InstallFrames(env)
    world:__InstallGameAPI(env)
end

function World:__NewObject(kind, name, parent)
    local methods = Methods[kind]
    assert(methods, "unknown object type " .. tostring(kind))
    local o = {
        __type = kind, __name = name, __world = self, __shown = true, __points = {},
        __scripts = {}, __children = {}, __regions = {}, __events = {}, __attributes = {},
        __w = 0, __h = 0, __strata = "MEDIUM", __level = 1, __alpha = 1, __scale = 1, __enabled = true,
    }
    setmetatable(o, { __index = methods })
    if parent then
        o.__parent = parent
        if kind ~= "Texture" and kind ~= "FontString" then
            table.insert(parent.__children, o)
        end
    end
    if name then
        self.env[name] = o
    end
    if kind ~= "Texture" and kind ~= "FontString" then
        table.insert(self.frames, o)
    end
    return o
end

function World:__InstallFrames(env)
    local world = self
    local kinds = {
        Frame = "Frame", Button = "Button", CheckButton = "CheckButton", EditBox = "EditBox",
        ScrollFrame = "ScrollFrame", Slider = "Slider", StatusBar = "StatusBar", GameTooltip = "GameTooltip",
        DropdownButton = "DropdownButton",
    }
    local function Region(f, kind, key, layer, subLevel)
        local r = RegionChild(world, f, kind, nil, layer)
        r.__subLevel = subLevel or 0
        f[key] = r
        return r
    end
    local function Child(f, kind, key)
        local c = world:__NewObject(kind, nil, f)
        f[key] = c
        return c
    end
    -- The game's grey marble, under the inset's border.
    local function Inset(f)
        Region(f, "Texture", "Bg", "BACKGROUND", -5)
        f.Bg:SetTexture("Interface\\FrameGeneral\\UI-Background-Marble")
        Child(f, "Frame", "NineSlice")
    end
    env.CreateFrame = function(frameType, name, parent, template)
        local kind = kinds[frameType]
        assert(kind, "CreateFrame: unsupported frame type " .. tostring(frameType))
        if kind == "DropdownButton" and world.state.noTemplates then
            error("CreateFrame: Unknown frame type 'DropdownButton'")
        end
        parent = ResolveFrame(world, parent)
        local templates = {}
        if template ~= nil then
            assert(type(template) == "string", "CreateFrame: template must be a string")
            for t in template:gmatch("[^,%s]+") do
                if not VALID_TEMPLATES[t] then
                    error("CreateFrame: template not verified on Forever: " .. t)
                end
                if GAME_TEMPLATES[t] and world.state.noTemplates then
                    error("CreateFrame: Couldn't find inherited node \"" .. t .. "\"")
                end
                templates[t] = true
            end
        end
        local f = world:__NewObject(kind, name, parent)
        if templates.ButtonFrameTemplate then
            -- The game's grey rock, under the title bar.
            Region(f, "Texture", "Bg", "BACKGROUND", -6)
            f.Bg:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock")
            f.Bg:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -21)
            f.Bg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
            Child(f, "Frame", "NineSlice")
            Child(f, "Frame", "PortraitContainer")
            Region(f.PortraitContainer, "Texture", "portrait", "OVERLAY")
            Child(f, "Frame", "TitleContainer")
            Region(f.TitleContainer, "FontString", "TitleText", "OVERLAY")
            f.SetTitle = function(frame, text)
                frame.TitleContainer.TitleText:SetText(text)
            end
            f.GetTitleText = function(frame)
                return frame.TitleContainer.TitleText
            end
            local close = Child(f, "Button", "CloseButton")
            close:SetPoint("TOPRIGHT", f, "TOPRIGHT", 1, 0)
            close.__scripts.OnClick = function(button)
                button:GetParent():Hide()
            end
            Inset(Child(f, "Frame", "Inset"))
            f.Inset:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -60)
            f.Inset:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 26)
            for _, key in ipairs({ "TopTileStreaks", "BtnCornerLeft", "BtnCornerRight", "ButtonBottomBorder" }) do
                Region(f, "Texture", key, "BORDER")
            end
        end
        if templates.InsetFrameTemplate then
            Inset(f)
        end
        if templates.PanelTabButtonTemplate then
            f.Text = RegionChild(world, f, "FontString", nil, "OVERLAY")
            f.__fontString = f.Text
            for _, key in ipairs({ "Left", "Middle", "Right", "LeftActive", "MiddleActive", "RightActive",
                "LeftHighlight", "MiddleHighlight", "RightHighlight" }) do
                Region(f, "Texture", key, "BACKGROUND")
            end
        end
        if templates.WowStyle1DropdownTemplate then
            f.Text = RegionChild(world, f, "FontString", nil, "ARTWORK")
            f.__fontString = f.Text
            Region(f, "Texture", "Arrow", "ARTWORK")
            Region(f, "Texture", "Background", "BACKGROUND")
        end
        if templates.UIDropDownMenuTemplate then
            Region(f, "FontString", "Text", "ARTWORK")
            Child(f, "Button", "Button")
        end
        if templates.BackdropTemplate then
            BackdropMethods(f)
        end
        if templates.UIPanelButtonTemplate or templates.UIPanelCloseButton then
            f.__fontString = RegionChild(world, f, "FontString", nil, "ARTWORK")
        end
        if templates.UIPanelCloseButton then
            f.__scripts.OnClick = function(button)
                local p = button:GetParent()
                if p then
                    p:Hide()
                end
            end
        end
        if templates.UICheckButtonTemplate then
            f.Text = RegionChild(world, f, "FontString", nil, "ARTWORK")
        end
        if templates.UIPanelScrollFrameTemplate then
            f.ScrollBar = world:__NewObject("Slider", nil, f)
        end
        return f
    end
    env.BackdropTemplateMixin = {}
    env.UIParent = world:__NewObject("Frame", "UIParent", nil)
    env.UIParent.__w, env.UIParent.__h, env.UIParent.__x, env.UIParent.__y = 1920, 1080, 0, 1080
    env.WorldFrame = world:__NewObject("Frame", "WorldFrame", nil)
    env.Minimap = world:__NewObject("Frame", "Minimap", env.UIParent)
    env.Minimap.__w, env.Minimap.__h, env.Minimap.__x, env.Minimap.__y = 140, 140, 1730, 1040
    env.GameTooltip = world:__NewObject("GameTooltip", "GameTooltip", env.UIParent)
    env.GameTooltip.__shown = false
    env.GameTooltip.__lines = {}
    local chat = { AddMessage = function(_, msg)
        CheckText(msg, "AddMessage")
        assert(type(msg) == "string", "AddMessage: string expected")
        table.insert(world.chat, msg)
    end }
    env.DEFAULT_CHAT_FRAME = chat
    env.ChatFrame1 = chat
    env.UIErrorsFrame = { AddMessage = function(_, msg)
        CheckText(msg, "UIErrorsFrame:AddMessage")
        table.insert(world.chat, "[error frame] " .. tostring(msg))
    end }
    env.UISpecialFrames = {}
    -- The game's functions for tabs, framed windows and menus: missing, like
    -- their templates, with noTemplates.
    if not world.state.noTemplates then
        local function TabByIndex(frame, i)
            local name = frame:GetName()
            return (frame.Tabs and frame.Tabs[i]) or (name and env[name .. "Tab" .. i])
        end
        env.PanelTemplates_SetNumTabs = function(frame, n)
            assert(type(n) == "number", "PanelTemplates_SetNumTabs: number expected")
            frame.numTabs = n
        end
        env.PanelTemplates_SelectTab = function(tab)
            tab.__selectedTab = true
            tab:Disable()
        end
        env.PanelTemplates_DeselectTab = function(tab)
            tab.__selectedTab = false
            tab:Enable()
        end
        env.PanelTemplates_SetTab = function(frame, id)
            frame.selectedTab = id
            for i = 1, frame.numTabs or 0 do
                local tab = TabByIndex(frame, i)
                assert(tab, "PanelTemplates_SetTab: no tab " .. i)
                if i == id then
                    env.PanelTemplates_SelectTab(tab)
                else
                    env.PanelTemplates_DeselectTab(tab)
                end
            end
        end
        env.PanelTemplates_TabResize = function(tab, padding, absSize, minWidth, maxWidth)
            local width = absSize or ((tab.Text and tab.Text:GetStringWidth() or 0) + 2 * (padding or 0) + 20)
            if minWidth then
                width = math.max(width, minWidth)
            end
            if maxWidth then
                width = math.min(width, maxWidth)
            end
            tab:SetWidth(width)
        end
        env.ButtonFrameTemplate_HidePortrait = function(f)
            f.PortraitContainer:Hide()
        end
        env.ButtonFrameTemplate_HideButtonBar = function(f)
            f.Inset:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 4)
            f.BtnCornerLeft:Hide()
            f.BtnCornerRight:Hide()
            f.ButtonBottomBorder:Hide()
        end
        env.ButtonFrameTemplate_HideAttic = function(f)
            f.Inset:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -24)
            f.TopTileStreaks:Hide()
        end
        env.MenuUtil = {
            CreateContextMenu = function(owner, generator)
                assert(type(owner) == "table", "CreateContextMenu: owner expected")
                assert(type(generator) == "function", "CreateContextMenu: function expected")
                local root = NewMenuDescription()
                generator(owner, root)
                world.contextMenu = { owner = owner, root = root }
                return world.contextMenu
            end,
        }
    end
    env.C_Texture = {
        GetAtlasInfo = function(atlas)
            assert(type(atlas) == "string", "GetAtlasInfo: atlas name expected")
            return AtlasInfo(world, atlas)
        end,
    }
    env.C_XMLUtil = {
        GetTemplateInfo = function(name)
            if VALID_TEMPLATES[name] and not (GAME_TEMPLATES[name] and world.state.noTemplates) then
                return { type = "Frame", width = 0, height = 0, keyValues = {} }
            end
            return nil
        end,
    }
    for _, font in ipairs({
        "GameFontNormal", "GameFontNormalSmall", "GameFontNormalLarge", "GameFontNormalHuge",
        "GameFontHighlight", "GameFontHighlightSmall", "GameFontHighlightLarge", "GameFontHighlightHuge",
        "GameFontDisable", "GameFontDisableSmall", "GameFontGreen", "GameFontRed", "ChatFontNormal",
        "NumberFontNormal", "GameFontWhite", "GameFontHighlightMedium", "GameFontNormalMed3",
        "SystemFont_Large", "GameFontHighlightOutline",
    }) do
        env[font] = { __font = font, GetFont = function() return "Fonts\\FRIZQT__.TTF", 12, "" end }
    end
    env.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
end

---------------------------------------------------------------------------
-- Clock and timers
---------------------------------------------------------------------------
function World:__AddTimer(delay, fn, ticker)
    assert(type(delay) == "number" and delay >= 0, "C_Timer: invalid delay")
    assert(type(fn) == "function", "C_Timer: function expected")
    self.timerSeq = self.timerSeq + 1
    local timer = { at = self.now + delay, seq = self.timerSeq, fn = fn, ticker = ticker }
    table.insert(self.timers, timer)
    return timer
end

-- Moves the clock forward, running the timers that fall due in order.
function World:Advance(seconds)
    local target = self.now + seconds
    local startUptime = self.uptime - self.now
    while true do
        local nextTimer, index
        for i, timer in ipairs(self.timers) do
            if timer.at <= target and (not nextTimer or timer.at < nextTimer.at
                or (timer.at == nextTimer.at and timer.seq < nextTimer.seq)) then
                nextTimer, index = timer, i
            end
        end
        if not nextTimer then
            break
        end
        table.remove(self.timers, index)
        self.now = math.max(self.now, nextTimer.at)
        self.uptime = startUptime + self.now
        local ticker = nextTimer.ticker
        local ok, err = true, nil
        if ticker then
            if not ticker.cancelled then
                ticker.count = ticker.count + 1
                ok, err = xpcall(function()
                    nextTimer.fn(ticker.handle)
                end, debug.traceback)
                if not ticker.cancelled and (not ticker.iterations or ticker.count < ticker.iterations) then
                    local t = self:__AddTimer(ticker.interval, nextTimer.fn, ticker)
                    ticker.current = t
                end
            end
        else
            ok, err = xpcall(nextTimer.fn, debug.traceback)
        end
        if not ok then
            -- As in the game: an error in a timer goes to the error handler.
            table.insert(self.errors, "timer: " .. tostring(err))
        end
    end
    self.now = target
    self.uptime = startUptime + self.now
end

-- Moves the clock forward in steps and runs the OnUpdate scripts of the
-- visible frames at each step, as the game does at every frame drawn.
function World:Run(seconds, step)
    step = step or 0.5
    local done = 0
    while done < seconds do
        local dt = math.min(step, seconds - done)
        self:Advance(dt)
        done = done + dt
        local copy = {}
        for i, f in ipairs(self.frames) do
            copy[i] = f
        end
        for _, f in ipairs(copy) do
            local script = f.__scripts.OnUpdate
            if script and f:IsVisible() then
                script(f, dt)
            end
        end
    end
end

function World:__NewTicker(interval, fn, iterations)
    assert(type(interval) == "number" and interval > 0, "C_Timer: invalid interval")
    local ticker = { interval = interval, iterations = iterations, count = 0, cancelled = false }
    local handle = {}
    function handle.Cancel()
        ticker.cancelled = true
    end
    function handle.IsCancelled()
        return ticker.cancelled
    end
    ticker.handle = handle
    ticker.current = self:__AddTimer(interval, fn, ticker)
    return handle
end

function World:PendingTimers()
    local n = 0
    for _, timer in ipairs(self.timers) do
        if not (timer.ticker and timer.ticker.cancelled) then
            n = n + 1
        end
    end
    return n
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
function World:__Register(frame, event)
    local list = self.registry[event]
    if not list then
        list = {}
        self.registry[event] = list
    end
    table.insert(list, frame)
end

function World:__Unregister(frame, event)
    local list = self.registry[event]
    if list then
        for i, f in ipairs(list) do
            if f == frame then
                table.remove(list, i)
                return
            end
        end
    end
end

function World:Fire(event, ...)
    local list = self.registry[event]
    if not list then
        return 0
    end
    local copy = {}
    for i, f in ipairs(list) do
        copy[i] = f
    end
    for _, f in ipairs(copy) do
        local handler = f.__scripts.OnEvent
        if handler and f.__events[event] then
            handler(f, event, ...)
        end
    end
    return #copy
end

function World:__FireVisibility(frame, shown)
    local script = frame.__scripts[shown and "OnShow" or "OnHide"]
    if script then
        script(frame)
    end
    for _, child in ipairs(frame.__children) do
        if child.__shown then
            self:__FireVisibility(child, shown)
        end
    end
end

---------------------------------------------------------------------------
-- Interaction helpers
---------------------------------------------------------------------------
function World:Click(frame, button)
    assert(frame, "Click: no frame")
    if frame.Click then
        frame:Click(button)
    elseif frame.__scripts.OnClick then
        frame.__scripts.OnClick(frame, button or "LeftButton", false)
    end
    if frame.__scripts.OnMouseUp then
        frame.__scripts.OnMouseUp(frame, button or "LeftButton")
    end
end

function World:Hover(frame)
    assert(frame, "Hover: no frame")
    if frame.__scripts.OnEnter then
        frame.__scripts.OnEnter(frame)
    end
    local tip = self.tooltip
    if frame.__scripts.OnLeave then
        frame.__scripts.OnLeave(frame)
    end
    return tip
end

function World:Wheel(frame, delta)
    if frame.__scripts.OnMouseWheel then
        frame.__scripts.OnMouseWheel(frame, delta)
    end
end

function World:Drag(frame)
    if frame.__scripts.OnDragStart then
        frame.__scripts.OnDragStart(frame, "LeftButton")
    end
    if frame.__scripts.OnDragStop then
        frame.__scripts.OnDragStop(frame)
    end
end

-- The texts of a menu: the menu of a dropdown, else the last context menu.
function World:MenuItems(owner)
    local root = owner and owner.__menu or (self.contextMenu and self.contextMenu.root)
    local texts = {}
    for _, item in ipairs(root and root.__items or {}) do
        if item.text then
            texts[#texts + 1] = item.text
        end
    end
    return texts
end

-- Picks a choice of a menu, by its text, as a click would.
function World:PickMenuItem(text, owner)
    local root = owner and owner.__menu or (self.contextMenu and self.contextMenu.root)
    assert(root, "PickMenuItem: no menu")
    for _, item in ipairs(root.__items) do
        if item.text == text then
            if item.kind == "radio" or item.kind == "checkbox" then
                item.setSelected(item.data)
            elseif item.kind == "button" and item.callback then
                item.callback(item.data)
            end
            self.contextMenu = nil
            -- The game shows the new choice on the dropdown.
            if owner and owner.GenerateMenu then
                owner:GenerateMenu()
            end
            return item
        end
    end
    error("PickMenuItem: no item " .. tostring(text))
end

-- Text of a tooltip, one string per line ("left | right").
function World:TooltipText(tip)
    tip = tip or self.tooltip
    local lines = {}
    if tip then
        for _, line in ipairs(tip.lines) do
            if line.right then
                table.insert(lines, tostring(line.left) .. " | " .. tostring(line.right))
            else
                table.insert(lines, tostring(line.left))
            end
        end
    end
    return table.concat(lines, "\n")
end

function World:ChatText()
    return table.concat(self.chat, "\n")
end

function World:ClearChat()
    self.chat = {}
end

-- Runs a slash command typed by the player.
function World:Slash(line)
    local env = self.env
    local command, rest = line:match("^(/%S+)%s*(.-)$")
    command = command:lower()
    for key, fn in pairs(env.SlashCmdList) do
        local i = 1
        while env["SLASH_" .. key .. i] do
            if env["SLASH_" .. key .. i]:lower() == command then
                fn(rest)
                return true
            end
            i = i + 1
        end
    end
    error("unknown slash command " .. command)
end

-- Every visible font string under a frame, for searching rendered text.
function World:VisibleText(frame)
    local out = {}
    local function walk(f)
        if not f.__shown then
            return
        end
        for _, r in ipairs(f.__regions) do
            if r.__shown and r.__type == "FontString" and r.__text and r.__text ~= "" then
                table.insert(out, r.__text)
            end
        end
        if f.__type == "EditBox" and f.__text then
            table.insert(out, f.__text)
        end
        for _, child in ipairs(f.__children) do
            walk(child)
        end
    end
    walk(frame)
    return table.concat(out, "\n")
end

-- Every frame (shown or not) under a frame, depth first.
function World:Descendants(frame)
    local out = {}
    local function walk(f)
        for _, child in ipairs(f.__children) do
            table.insert(out, child)
            walk(child)
        end
    end
    walk(frame)
    return out
end

---------------------------------------------------------------------------
-- Game state helpers used by the API below
---------------------------------------------------------------------------
function World:ServerDate(t)
    return os.date("!*t", (t or self.now) + self.state.serverOffset)
end

function World:SecondsUntilDailyReset()
    local d = self:ServerDate()
    local secondsToday = d.hour * 3600 + d.min * 60 + d.sec
    local resetAt = self.state.resetHour * 3600
    local s = (resetAt - secondsToday) % 86400
    if s == 0 then
        s = 86400
    end
    return s
end

function World:SecondsUntilWeeklyReset()
    local d = self:ServerDate()
    local daily = self:SecondsUntilDailyReset()
    -- Weekday of the next daily reset.
    local resetDay = (d.wday - 1 + ((d.hour * 3600 + d.min * 60 + d.sec) >= self.state.resetHour * 3600 and 1 or 0)) % 7 + 1
    local days = (self.state.resetWeekday - resetDay) % 7
    return daily + days * 86400
end

function World:RankInfo()
    local r = self.state.rank
    local total = r.total
    local rank = 0
    while rank < r.maxLevel and TotalForRank(rank + 1) <= total do
        rank = rank + 1
    end
    local earned = total - TotalForRank(rank)
    local threshold = rank < r.maxLevel and RANK_COSTS[rank + 1] or 0
    return rank, earned, threshold
end

function World:Wrap(flag, value)
    if self.state.secret[flag] then
        return Mock.Secret(value)
    end
    return value
end

---------------------------------------------------------------------------
-- Game API
---------------------------------------------------------------------------
function World:__InstallGameAPI(env)
    local world = self
    local state = function() return world.state end

    env.GetLocale = function() return state().locale end
    env.GetBuildInfo = function()
        local b = state().build
        return b.version, b.build, b.date, b.toc
    end
    env.GetRealmName = function() return state().realm end
    env.InCombatLockdown = function() return state().inCombat end
    env.IsShiftKeyDown = function() return state().shift end
    env.IsControlKeyDown = function() return false end
    env.IsAltKeyDown = function() return false end
    env.GetCursorPosition = function() return state().cursor[1], state().cursor[2] end
    env.GetNumGroupMembers = function() return state().groupSize end
    env.IsInGroup = function() return state().groupSize > 0 end
    env.IsInRaid = function() return state().groupSize > 5 end
    env.UNKNOWNOBJECT = "Unknown"

    -- Unit functions
    env.UnitName = function(unit)
        if unit ~= "player" then
            return nil
        end
        local p = state().player
        return world:Wrap("name", p.name), world:Wrap("name", p.surname)
    end
    env.UnitClass = function(unit)
        if unit ~= "player" then
            return nil
        end
        local p = state().player
        return p.classLocalized, p.class, p.classID
    end
    env.UnitFactionGroup = function(unit)
        if unit ~= "player" then
            return nil
        end
        local p = state().player
        return world:Wrap("faction", p.faction), world:Wrap("faction", p.faction)
    end
    env.UnitLevel = function(unit)
        if unit ~= "player" then
            return 0
        end
        return world:Wrap("level", state().player.level)
    end
    env.UnitGUID = function(unit)
        if unit ~= "player" then
            return nil
        end
        return world:Wrap("guid", state().player.guid)
    end
    env.RAID_CLASS_COLORS = {
        WARRIOR = { r = 0.78, g = 0.61, b = 0.43, colorStr = "ffc79c6e" },
        MAGE = { r = 0.25, g = 0.78, b = 0.92, colorStr = "ff3fc7eb" },
        PRIEST = { r = 1, g = 1, b = 1, colorStr = "ffffffff" },
        ROGUE = { r = 1, g = 0.96, b = 0.41, colorStr = "fffff569" },
        HUNTER = { r = 0.67, g = 0.83, b = 0.45, colorStr = "ffabd473" },
        PALADIN = { r = 0.96, g = 0.55, b = 0.73, colorStr = "fff58cba" },
        SHAMAN = { r = 0, g = 0.44, b = 0.87, colorStr = "ff0070de" },
        WARLOCK = { r = 0.53, g = 0.53, b = 0.93, colorStr = "ff8787ed" },
        DRUID = { r = 1, g = 0.49, b = 0.04, colorStr = "ffff7d0a" },
    }

    -- Rank: renown of the major faction 2800.
    env.C_MajorFactions = {
        GetMajorFactionProgressionInfo = function(factionID)
            if factionID ~= 2800 then
                return nil
            end
            if state().secret.rankInfo then
                return Mock.Secret({})
            end
            local r = state().rank
            local rank, earned, threshold = world:RankInfo()
            return {
                renownLevel = world:Wrap("rank", rank),
                renownReputationEarned = world:Wrap("rank", earned),
                renownLevelThreshold = world:Wrap("rank", threshold),
                maxLevel = world:Wrap("rank", r.maxLevel),
                weekNumber = world:Wrap("rank", r.week),
                currentWeekProgressiveMaxLevel = world:Wrap("rank", r.capLevel),
            }
        end,
        GetTotalReputationForRenownLevel = function(factionID, level)
            if factionID ~= 2800 then
                return nil
            end
            return world:Wrap("rankTotal", TotalForRank(level))
        end,
    }
    env.GetCurrentArenaSeason = function() return world:Wrap("season", state().season) end

    env.C_DateAndTime = {
        GetSecondsUntilWeeklyReset = function() return world:Wrap("reset", world:SecondsUntilWeeklyReset()) end,
        GetSecondsUntilDailyReset = function() return world:Wrap("reset", world:SecondsUntilDailyReset()) end,
        GetCurrentCalendarTime = function()
            local d = world:ServerDate()
            return { year = d.year, month = d.month, monthDay = d.day, weekday = d.wday, hour = d.hour, minute = d.min }
        end,
    }
    env.GetQuestResetTime = function() return world:SecondsUntilDailyReset() end

    -- Instances and battlegrounds
    env.GetInstanceInfo = function()
        local inst = state().instance
        if inst then
            return world:Wrap("instance", inst.name), world:Wrap("instance", inst.type), 0, "", 40, 0, false,
                world:Wrap("instance", inst.id), 40, nil
        end
        return state().zone, "none", 0, "", 0, 0, false, 0, 0, nil
    end
    env.IsInInstance = function()
        local inst = state().instance
        return inst ~= nil, inst and inst.type or "none"
    end
    env.GetNumBattlegroundTypes = function() return #state().battlegrounds end
    env.GetBattlefieldArenaFaction = function() return world:Wrap("score", state().battlefieldFaction) end
    env.C_PvP = {
        IsBattleground = function()
            local inst = state().instance
            return inst ~= nil and inst.type == "pvp"
        end,
        GetBattlegroundInfo = function(i)
            local bg = state().battlegrounds[i]
            if not bg then
                return nil
            end
            return {
                name = bg.name, mapID = bg.mapID, isRandom = bg.isRandom or false,
                isTrainingGround = bg.isTrainingGround or false, canEnter = bg.canEnter ~= false,
                isHoliday = bg.isHoliday or false, minPlayers = 10, maxPlayers = 40,
                bgID = bg.bgID or i, instanceType = 0,
            }
        end,
        GetActiveMatchWinner = function() return world:Wrap("score", state().matchWinner) end,
        GetScoreInfoByPlayerGuid = function(guid)
            local score = state().score
            if not score or state().inMatchHidden then
                return nil
            end
            if Mock.IsSecret(guid) then
                return nil
            end
            if guid ~= state().player.guid then
                return nil
            end
            if state().secret.scoreTable then
                return Mock.Secret({})
            end
            local copy = {}
            for k, v in pairs(score) do
                copy[k] = world:Wrap("score", v)
            end
            return copy
        end,
    }

    -- Queues
    env.GetMaxBattlefieldID = function() return state().maxQueues end
    env.GetBattlefieldStatus = function(i)
        local q = state().queues[i]
        if not q then
            return "none", nil, 0, 0, false, "BATTLEGROUND", nil, "DAMAGER", false, nil, nil, true
        end
        return world:Wrap("queue", q.status), world:Wrap("queue", q.mapName), 0, 0, false, "BATTLEGROUND",
            nil, "DAMAGER", q.asGroup or false, nil, nil, not q.asGroup
    end
    env.GetBattlefieldTimeWaited = function(i)
        local q = state().queues[i]
        if not q or not q.queuedAt then
            return 0
        end
        local untilTime = q.popAt or world.now
        return world:Wrap("queueTime", math.floor((untilTime - q.queuedAt) * 1000))
    end
    env.GetBattlefieldEstimatedWaitTime = function(i)
        local q = state().queues[i]
        return world:Wrap("queueTime", q and q.estimate or 0)
    end
    env.GetBattlefieldPortExpiration = function(i)
        local q = state().queues[i]
        if not q or q.status ~= "confirm" then
            return 0
        end
        return world:Wrap("queueTime", math.max(0, math.floor(q.expiresAt - world.now)))
    end

    -- Calendar
    env.C_Calendar = {
        OpenCalendar = function()
            local cal = state().calendar
            cal.opened = true
            if not cal.monthShown then
                local d = world:ServerDate()
                cal.monthShown = { year = d.year, month = d.month }
            end
            if cal.autoLoad and not cal.loaded then
                world:__AddTimer(cal.delay, function()
                    cal.loaded = true
                    world:Fire("CALENDAR_UPDATE_EVENT_LIST")
                end)
            end
        end,
        GetMonthInfo = function(offset)
            local cal = state().calendar
            local shown = cal.monthShown
            if not shown then
                local d = world:ServerDate()
                shown = { year = d.year, month = d.month }
            end
            local m = shown.month + (offset or 0)
            local y = shown.year + math.floor((m - 1) / 12)
            m = (m - 1) % 12 + 1
            return { year = y, month = m, numDays = 31, firstWeekday = 1 }
        end,
        GetNumDayEvents = function(offset, day)
            local cal = state().calendar
            if not cal.loaded then
                return 0
            end
            local info = env.C_Calendar.GetMonthInfo(offset)
            local list = cal.events[DateKey(info.year, info.month, day)]
            return list and #list or 0
        end,
        GetDayEvent = function(offset, day, index)
            local cal = state().calendar
            local info = env.C_Calendar.GetMonthInfo(offset)
            local list = cal.events[DateKey(info.year, info.month, day)]
            return list and list[index]
        end,
    }

    -- Honorable kills
    env.GetPVPLifetimeStats = function()
        local p = state().pvp
        if p.lifetime == nil then
            return nil
        end
        return world:Wrap("kills", p.lifetime), 0
    end
    env.GetPVPSessionStats = function() return world:Wrap("kills", state().pvp.today), 0 end
    env.GetPVPYesterdayStats = function() return world:Wrap("kills", state().pvp.yesterday), 0 end
    env.GetPVPThisWeekStats = function() return world:Wrap("kills", state().pvp.thisWeek), 0 end
    env.GetPVPLastWeekStats = function() return world:Wrap("kills", state().pvp.lastWeek), 0 end
    env.GetStatistic = function(id)
        if id == 588 and state().pvp.statistic then
            return tostring(state().pvp.statistic)
        end
        return "--"
    end

    -- Add-ons
    local function AddonInfo(name)
        return state().addons[name]
    end
    env.C_AddOns = {
        GetAddOnMetadata = function(name, field)
            local a = AddonInfo(name)
            if not a then
                return nil
            end
            if field == "Version" then
                return a.version
            elseif field == "Title" then
                return a.title
            end
            return nil
        end,
        IsAddOnLoaded = function(name)
            local a = AddonInfo(name)
            return a ~= nil and a.loaded == true, a ~= nil and a.loaded == true
        end,
        GetAddOnInfo = function(name)
            local a = AddonInfo(name)
            if not a then
                return name, nil, nil, false, "MISSING", "INSECURE", false
            end
            return name, a.title, "", not a.disabled, a.disabled and "DISABLED" or nil, "INSECURE", false
        end,
        DoesAddOnExist = function(name) return AddonInfo(name) ~= nil end,
    }
    env.GetAddOnMetadata = env.C_AddOns.GetAddOnMetadata

    -- Sounds, client icon
    env.SOUNDKIT = {
        IG_MAINMENU_OPTION_CHECKBOX_ON = 856, IG_MAINMENU_OPTION_CHECKBOX_OFF = 857,
        PVP_THROUGH_QUEUE = 8459, READY_CHECK = 8960, RAID_WARNING = 8959,
        ALARM_CLOCK_WARNING_3 = 12889, IG_CHARACTER_INFO_TAB = 841, U_CHAT_SCROLL_BUTTON = 1115,
        IG_MAINMENU_OPEN = 850, IG_MAINMENU_CLOSE = 851,
    }
    env.PlaySound = function(id, channel)
        table.insert(world.sounds, { id = id, channel = channel })
        return true
    end
    env.PlaySoundFile = function(file, channel)
        table.insert(world.sounds, { file = file, channel = channel })
        return true
    end
    env.FlashClientIcon = function()
        world.flashes = world.flashes + 1
    end

    -- Options window
    local categories = {}
    env.Settings = {
        RegisterCanvasLayoutCategory = function(frame, name)
            local cat = { ID = #categories + 1, name = name, frame = frame }
            cat.GetID = function(c) return c.ID end
            table.insert(categories, cat)
            return cat
        end,
        RegisterAddOnCategory = function(cat) cat.registered = true end,
        OpenToCategory = function(id)
            for _, cat in ipairs(categories) do
                if cat.ID == id then
                    world.openedOptions = cat
                    cat.frame:Show()
                end
            end
        end,
    }
    world.categories = categories

    -- Messages between add-ons: the add-on must never send any in 1.0.
    env.C_ChatInfo = {
        SendAddonMessage = function(...)
            table.insert(world.addonMessages, { ... })
        end,
        RegisterAddonMessagePrefix = function() return true end,
    }
    env.C_BattleNet = {
        SendGameData = function(...)
            table.insert(world.addonMessages, { ... })
        end,
    }

    env.SlashCmdList = {}
    env.hooksecurefunc = function(a, b, c)
        local t, name, fn = env, a, b
        if type(a) == "table" then
            t, name, fn = a, b, c
        end
        local old = t[name]
        t[name] = function(...)
            local r = { old(...) }
            fn(...)
            return unpack(r)
        end
    end
end

---------------------------------------------------------------------------
-- Scenario helpers
---------------------------------------------------------------------------
-- Loads the add-on into a fresh environment, with the saved variables of the
-- previous session, as the game does at each login or /reload.
function World:LoadAddon(loader)
    self.loader = loader or self.loader
    self.registry = {}
    self.timers = {}
    self.frames = {}
    self.tooltip = nil
    self:__BuildEnv()
    for name, value in pairs(self.saved) do
        self.env[name] = DeepCopy(value, nil, name)
    end
    if self.beforeLoad then
        self.beforeLoad(self.env) -- lets a test watch the add-on's globals
    end
    self.ns = self.loader.Load(self.env)
    return self.ns
end

-- First login of a session: ADDON_LOADED, PLAYER_LOGIN, PLAYER_ENTERING_WORLD.
function World:Login(opts)
    opts = opts or {}
    self:LoadAddon(opts.loader)
    for _, name in ipairs(opts.loadedBefore or {}) do
        self:Fire("ADDON_LOADED", name)
    end
    self:Fire("ADDON_LOADED", "BattleLedgerForever")
    self:Fire("PLAYER_LOGIN")
    self:Fire("PLAYER_ENTERING_WORLD", not opts.reload, opts.reload or false)
    self:Fire("SPELLS_CHANGED")
    return self.ns
end

-- Saves the variables, as the game does at logout or /reload.
function World:SaveVariables()
    for _, name in ipairs({ "BattleLedgerForeverDB" }) do
        local value = self.env[name]
        if value ~= nil then
            self.saved[name] = DeepCopy(value, nil, name)
        else
            self.saved[name] = nil
        end
    end
end

function World:Reload()
    self:Fire("PLAYER_LOGOUT")
    self:SaveVariables()
    return self:Login({ reload = true })
end

function World:Relog()
    self:Fire("PLAYER_LOGOUT")
    self:SaveVariables()
    return self:Login({ reload = false })
end

function World:SetSecret(flag, on)
    self.state.secret[flag] = on and true or nil
end

function World:AddPoints(points)
    local r = self.state.rank
    local before = select(1, self:RankInfo())
    local capTotal = TotalForRank(r.capLevel)
    r.total = math.min(r.total + points, math.max(capTotal, r.total))
    self:Fire("UPDATE_FACTION")
    local after = select(1, self:RankInfo())
    if after > before then
        self:Fire("MAJOR_FACTION_RENOWN_LEVEL_CHANGED", 2800, after, before)
    end
end

function World:EnterBG(name, id, opts)
    opts = opts or {}
    self.state.instance = { name = name, type = "pvp", id = id }
    self.state.matchWinner = nil
    self.state.score = nil
    self:Fire("PLAYER_ENTERING_WORLD", opts.isInitialLogin or false, opts.isReloadingUi or false)
    self:Fire("ZONE_CHANGED_NEW_AREA")
end

-- End of the match: winner is 0 (Horde), 1 (Alliance) or 255 (draw).
function World:EndMatch(winner, duration, opts)
    opts = opts or {}
    self.state.matchWinner = winner
    self.state.score = opts.score
    if opts.points and not opts.pointsLater then
        self:AddPoints(opts.points)
    end
    if opts.kills then
        self.state.pvp.today = self.state.pvp.today + opts.kills
        self.state.pvp.lifetime = self.state.pvp.lifetime + opts.kills
        self:Fire("PLAYER_PVP_KILLS_CHANGED")
    end
    self:Fire("PVP_MATCH_COMPLETE", opts.eventWinner ~= nil and opts.eventWinner or winner, duration)
end

function World:LeaveBG()
    self.state.instance = nil
    self.state.matchWinner = nil
    self:Fire("PLAYER_ENTERING_WORLD", false, false)
    self:Fire("ZONE_CHANGED_NEW_AREA")
end

-- One complete match: enter, play, end, leave, wait for the recording.
function World:PlayMatch(name, id, opts)
    opts = opts or {}
    self:EnterBG(name, id)
    self:Advance(opts.length or 1200)
    if opts.kills then
        self.state.pvp.today = self.state.pvp.today + opts.kills
        self.state.pvp.lifetime = self.state.pvp.lifetime + opts.kills
    end
    local winner = opts.winner
    if winner == nil then
        winner = opts.result == "loss" and (1 - self.state.battlefieldFaction) or self.state.battlefieldFaction
    end
    self:EndMatch(winner, opts.duration or opts.length or 1200, {
        score = opts.score, points = opts.points, pointsLater = opts.pointsLater,
    })
    self:Advance(opts.stay or 20)
    self:LeaveBG()
    if opts.pointsLater and opts.points then
        self:Advance(opts.pointsLaterDelay or 5)
        self:AddPoints(opts.points)
    end
    self:Advance(opts.after or 20)
end

-- Queue helpers. Each change fires UPDATE_BATTLEFIELD_STATUS.
function World:Queue(slot, mapName, opts)
    opts = opts or {}
    self.state.queues[slot] = {
        status = "queued", mapName = mapName, queuedAt = self.now - (opts.waited or 0),
        estimate = opts.estimate or 300000, asGroup = opts.asGroup,
    }
    self:Fire("UPDATE_BATTLEFIELD_STATUS", slot)
end

function World:QueuePop(slot, opts)
    opts = opts or {}
    local q = self.state.queues[slot]
    q.status = "confirm"
    q.popAt = self.now
    q.expiresAt = self.now + (opts.expiration or 90)
    if opts.mapName then
        q.mapName = opts.mapName
    end
    self:Fire("UPDATE_BATTLEFIELD_STATUS", slot)
end

function World:QueueEnter(slot, id)
    local q = self.state.queues[slot]
    q.status = "active"
    self:Fire("UPDATE_BATTLEFIELD_STATUS", slot)
    self:EnterBG(q.mapName, id)
end

function World:QueueDrop(slot)
    self.state.queues[slot] = nil
    self:Fire("UPDATE_BATTLEFIELD_STATUS", slot)
end

-- After leaving the battleground, the slot goes back to "none".
function World:QueueClearActive()
    for slot, q in pairs(self.state.queues) do
        if q.status == "active" then
            self.state.queues[slot] = nil
            self:Fire("UPDATE_BATTLEFIELD_STATUS", slot)
        end
    end
end

-- A Call to Arms holiday in the calendar, from start to finish (server time).
function World:AddCalendarHoliday(title, startDay, endDay, opts)
    opts = opts or {}
    local cal = self.state.calendar
    local function parse(s)
        local y, m, d = s:match("^(%d+)%-(%d+)%-(%d+)$")
        return tonumber(y), tonumber(m), tonumber(d)
    end
    local sy, sm, sd = parse(startDay)
    local ey, em, ed = parse(endDay)
    local startTime = { year = sy, month = sm, monthDay = sd, hour = opts.startHour or 10, minute = 0 }
    local endTime = { year = ey, month = em, monthDay = ed, hour = opts.endHour or 6, minute = 0 }
    local t = os.time({ year = sy, month = sm, day = sd, hour = 12 })
    local last = os.time({ year = ey, month = em, day = ed, hour = 12 })
    while t <= last + 1 do
        local d = os.date("*t", t)
        local key = DateKey(d.year, d.month, d.day)
        local seq = "ONGOING"
        if key == startDay then
            seq = "START"
        elseif key == endDay then
            seq = "END"
        end
        cal.events[key] = cal.events[key] or {}
        table.insert(cal.events[key], {
            title = title, calendarType = "HOLIDAY", sequenceType = seq,
            startTime = startTime, endTime = endTime, eventType = 0,
        })
        t = t + 86400
    end
end

return Mock
