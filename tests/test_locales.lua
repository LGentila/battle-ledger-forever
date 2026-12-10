-- Texts: both languages complete, formats that work, characters the game's
-- font can draw, and every text used by the code defined.
local T, H = ...

local function Locales()
    local w = H.LoggedIn()
    return w.ns.Locales.enUS, w.ns.Locales.frFR
end

local SPEC = "%%[%-+ #0]*%d*%.?%d*[%a%%]"

-- The sequence of %-specifiers of a text ("%s %d" -> { "s", "d" }).
local function Specifiers(text)
    local list = {}
    for spec in text:gmatch(SPEC) do
        local kind = spec:sub(-1)
        if kind ~= "%" then
            table.insert(list, kind)
        end
    end
    return list
end

local SAMPLES = { s = "Warsong Gulch", d = 12, i = 12, f = 1.5, x = 255, X = 255, c = 65, q = "x", g = 1.5 }

-- Every text but the date formats (DATE_*), which are for date().
local function EachText(enUS, frFR, fn)
    for key, en in pairs(enUS) do
        if type(en) == "string" and not key:match("^DATE_") then
            fn(key, en, frFR[key])
        end
    end
    for i, en in ipairs(enUS.HELP) do
        fn("HELP" .. i, en, frFR.HELP[i])
    end
end

T.test("every text exists in English and in French", function()
    local enUS, frFR = Locales()
    local count = 0
    for key, value in pairs(enUS) do
        T.ok(frFR[key] ~= nil, "missing in French: " .. key)
        T.eq(type(frFR[key]), type(value), key)
        count = count + 1
    end
    for key in pairs(frFR) do
        T.ok(enUS[key] ~= nil, "missing in English: " .. key)
    end
    T.eq(#frFR.HELP, #enUS.HELP)
    T.ok(count > 300, "about 400 texts expected, found " .. count)
end)

T.test("both languages use the same specifiers, in the same order", function()
    local enUS, frFR = Locales()
    EachText(enUS, frFR, function(key, en, fr)
        T.eq(table.concat(Specifiers(fr), ","), table.concat(Specifiers(en), ","), key)
    end)
end)

T.test("every text with %s or %d formats with example values", function()
    local enUS, frFR = Locales()
    EachText(enUS, frFR, function(key, en, fr)
        for _, text in ipairs({ en, fr }) do
            local args = {}
            for _, kind in ipairs(Specifiers(text)) do
                local sample = SAMPLES[kind]
                T.ok(sample ~= nil, key .. ": unexpected specifier %" .. kind)
                table.insert(args, sample)
            end
            local ok, result = pcall(string.format, text, unpack(args))
            T.ok(ok, key .. ": " .. tostring(result))
        end
    end)
end)

T.test("date formats work with date()", function()
    local enUS, frFR = Locales()
    for key, en in pairs(enUS) do
        if key:match("^DATE_") then
            for _, fmt in ipairs({ en, frFR[key] }) do
                local ok, text = pcall(os.date, fmt, 1796738400)
                T.ok(ok and type(text) == "string" and text ~= "", key)
            end
        end
    end
end)

T.test("only characters the game's font draws well", function()
    local enUS, frFR = Locales()
    EachText(enUS, frFR, function(key, en, fr)
        for _, text in ipairs({ en, fr }) do
            -- UTF-8 lead bytes above 0xC3 start code points above U+00FF.
            T.no(text:find("[\196-\255]"), key .. ": character above U+00FF in " .. text)
            T.no(text:find("~", 1, true), key .. ": tilde in " .. text)
            local rest = text:gsub("||", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|n", "")
                :gsub("|T[^|]*|t", "")
            T.no(rest:find("|", 1, true), key .. ": stray escape character in " .. text)
        end
    end)
end)

T.test("French typography: a space before : ! and ?", function()
    local _, frFR = Locales()
    for key, fr in pairs(frFR) do
        if type(fr) == "string" and key ~= "COLON" then
            T.no(fr:find("[^%s]: "), key .. ": missing space before the colon in " .. fr)
            T.no(fr:find("[^%s%%][!?]"), key .. ": missing space before ! or ? in " .. fr)
        end
    end
end)

T.test("every text used by the code is defined", function()
    local enUS = Locales()
    local files = {}
    for _, file in ipairs(H.loader.files) do
        if file:match("%.lua$") then
            table.insert(files, file)
        end
    end
    local missing, used = {}, 0
    for _, file in ipairs(files) do
        local source = H.loader.sources[file]
        for key in source:gmatch("%f[%w_]L%.([%u][%u%d_]*)") do
            used = used + 1
            if enUS[key] == nil then
                table.insert(missing, file .. ": L." .. key)
            end
        end
    end
    T.eq(table.concat(missing, "\n"), "", "texts used but not defined")
    T.ok(used > 30, "texts used by the code: " .. used)
end)

-- Texts read with a built name: L["SEED_" .. source], L["SOUND_" .. n],
-- L["NOTE_" .. note], and the option rows named in a table.
local DYNAMIC = { "^SEED_", "^SOUND_%d+$", "^NOTE_", "^OPT_ROW_" }

T.test("every text defined is used by the code", function()
    local enUS = Locales()
    local code = {}
    for _, file in ipairs(H.loader.files) do
        local source = H.loader.sources[file]
        if file == "Locales.lua" then
            -- Leave out the definitions, keep the code after them.
            source = source:gsub("\n    [%u][%u%d_]* = {[^\n]*", "")
        end
        if file:match("%.lua$") then
            table.insert(code, source)
        end
    end
    code = table.concat(code, "\n")
    local unused = {}
    for key in pairs(enUS) do
        local used = code:find("%f[%w_]L%." .. key .. "%f[^%w_]") or code:find('"' .. key .. '"', 1, true)
        for _, pattern in ipairs(DYNAMIC) do
            used = used or key:match(pattern)
        end
        if not used then
            table.insert(unused, key)
        end
    end
    table.sort(unused)
    T.eq(table.concat(unused, " "), "", "texts defined but never used")
end)

T.test("French clients get French texts, others English", function()
    T.eq(H.LoggedIn({ locale = "frFR" }).ns.L.TAB_SUMMARY, "Résumé")
    T.eq(H.LoggedIn({ locale = "deDE" }).ns.L.TAB_SUMMARY, "Summary")
    T.eq(H.LoggedIn({ locale = "enGB" }).ns.L.TAB_SUMMARY, "Summary")
end)

T.test("key binding texts", function()
    local w = H.LoggedIn({ locale = "frFR" })
    T.eq(w.env.BINDING_HEADER_BATTLELEDGERFOREVER, "Battle Ledger Forever")
    T.eq(w.env.BINDING_NAME_BATTLELEDGERFOREVER_TOGGLE, "Ouvrir ou fermer le panneau")
end)
