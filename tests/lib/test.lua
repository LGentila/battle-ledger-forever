-- A small test framework: named tests, assertions, a summary at the end.

local T = {
    passed = 0,
    failed = 0,
    failures = {},
    group = nil,
    notes = {},
}

local function Describe(value)
    if type(value) == "string" then
        return string.format("%q", value)
    end
    return tostring(value)
end

function T.Group(name)
    T.group = name
end

-- Worlds created during the current test: an error the add-on reported to
-- the game's error handler fails the test, unless the test expects it.
T.worlds = {}

function T.test(name, fn)
    local fullName = (T.group and (T.group .. ": ") or "") .. name
    T.worlds = {}
    local ok, err = xpcall(fn, debug.traceback)
    if ok then
        for _, world in ipairs(T.worlds) do
            if #world.errors > 0 and not world.allowErrors then
                ok, err = false, "Lua errors reported by the add-on:\n" .. table.concat(world.errors, "\n---\n")
                break
            end
        end
    end
    T.worlds = {}
    if ok then
        T.passed = T.passed + 1
    else
        T.failed = T.failed + 1
        table.insert(T.failures, { name = fullName, err = err })
        io.write("FAIL  ", fullName, "\n", tostring(err), "\n\n")
    end
end

-- A measured time or other value worth showing in the report.
function T.Note(text)
    table.insert(T.notes, text)
end

function T.eq(actual, expected, msg)
    if actual ~= expected then
        error((msg and (msg .. ": ") or "") .. "expected " .. Describe(expected) .. ", got " .. Describe(actual), 2)
    end
end

function T.ok(value, msg)
    if not value then
        error(msg or "expected a true value", 2)
    end
end

function T.no(value, msg)
    if value then
        error(msg or ("expected a false value, got " .. Describe(value)), 2)
    end
end

function T.near(actual, expected, eps, msg)
    eps = eps or 1e-6
    if type(actual) ~= "number" or math.abs(actual - expected) > eps then
        error((msg and (msg .. ": ") or "") .. "expected about " .. Describe(expected) .. ", got " .. Describe(actual), 2)
    end
end

function T.contains(haystack, needle, msg)
    if type(haystack) ~= "string" or not haystack:find(needle, 1, true) then
        error((msg and (msg .. ": ") or "") .. "expected to find " .. Describe(needle) .. " in:\n" .. tostring(haystack), 2)
    end
end

function T.notContains(haystack, needle, msg)
    if type(haystack) == "string" and haystack:find(needle, 1, true) then
        error((msg and (msg .. ": ") or "") .. "did not expect " .. Describe(needle) .. " in:\n" .. haystack, 2)
    end
end

function T.noErrors(world)
    if #world.errors > 0 then
        error("Lua errors reported:\n" .. table.concat(world.errors, "\n---\n"), 2)
    end
end

function T.raises(fn, pattern, msg)
    local ok, err = pcall(fn)
    if ok then
        error((msg and (msg .. ": ") or "") .. "expected an error", 2)
    end
    if pattern and not tostring(err):find(pattern) then
        error((msg and (msg .. ": ") or "") .. "unexpected error: " .. tostring(err), 2)
    end
end

return T
