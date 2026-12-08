-- Loads the add-on's files in the order of its TOC, into a test environment,
-- the way the game does: each file receives the add-on name and a shared
-- namespace table as its "..." arguments.

local Loader = {}

function Loader.New(root)
    local tocPath = root .. "/BattleLedgerForever.toc"
    local files, metadata = {}, {}
    for line in io.lines(tocPath) do
        line = line:gsub("\r", "")
        local key, value = line:match("^##%s*([^:]+):%s*(.-)%s*$")
        if key then
            metadata[key] = value
        elseif line ~= "" and not line:match("^#") then
            table.insert(files, (line:gsub("\\", "/")))
        end
    end
    local sources = {}
    for _, file in ipairs(files) do
        if file:match("%.lua$") then
            local handle = assert(io.open(root .. "/" .. file, "rb"), "missing file listed in the TOC: " .. file)
            sources[file] = handle:read("*a")
            handle:close()
        end
    end
    local loader = { files = files, metadata = metadata, sources = sources }

    function loader.Load(env)
        local ns = {}
        for _, file in ipairs(files) do
            local source = sources[file]
            if source then
                local chunk = assert(loadstring(source, "@" .. file))
                setfenv(chunk, env)
                chunk("BattleLedgerForever", ns)
            end
        end
        return ns
    end

    return loader
end

return Loader
