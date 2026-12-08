-- Test runner: lua5.1 tests/run.lua [name filter]
-- Runs every test file listed below in a simulated game, prints the failures,
-- the number of tests passed and failed, and exits with an error code if any
-- test failed.

local function Dirname(path)
    return path:match("^(.*)[/\\][^/\\]*$") or "."
end

local scriptDir = Dirname(arg and arg[0] or "tests/run.lua")
local root = Dirname(scriptDir)
if scriptDir == "." then
    root = ".."
end
package.path = scriptDir .. "/?.lua;" .. package.path

local T = require("lib.test")
local H = require("lib.helpers")
H.Init(root)

local FILES = {
    "test_mock",
    "test_core",
    "test_locales",
    "test_rank",
    "test_battlegrounds",
    "test_kills",
    "test_queue",
    "test_matches",
    "test_stats",
    "test_import",
    "test_share",
    "test_export",
    "test_secret",
    "test_ui",
    "test_slash",
    "test_perf",
}

-- Every test file must be listed, so none is forgotten.
local listed = {}
for _, name in ipairs(FILES) do
    listed[name] = true
end
local pipe = io.popen and io.popen('ls "' .. scriptDir .. '"')
if pipe then
    for file in pipe:lines() do
        local name = file:match("^(test_[%w_]+)%.lua$")
        if name and not listed[name] then
            T.test("runner", function()
                error("test file not listed in tests/run.lua: " .. file)
            end)
        end
    end
    pipe:close()
end

local filter = arg and arg[1]
local started = os.clock()
for _, name in ipairs(FILES) do
    if not filter or name:find(filter, 1, true) then
        local path = scriptDir .. "/" .. name .. ".lua"
        local chunk, err = loadfile(path)
        if not chunk then
            T.test(name, function()
                error(err)
            end)
        else
            T.Group(name)
            chunk(T, H)
            T.Group(nil)
        end
    end
end

io.write(string.format("\n%d tests passed, %d failed (%.1f s)\n", T.passed, T.failed, os.clock() - started))
if #T.notes > 0 then
    io.write("\nMeasured:\n")
    for _, note in ipairs(T.notes) do
        io.write("  ", note, "\n")
    end
end
if T.failed > 0 then
    io.write("\nFailed tests:\n")
    for _, failure in ipairs(T.failures) do
        io.write("  ", failure.name, "\n")
    end
    os.exit(1)
end
os.exit(0)
