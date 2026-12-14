-- Name → item ID lookup over the bundled database (BagChecker_Data addon).
-- The data addon is load-on-demand: Ensure() loads it on first use. Lookup
-- and search are pure over the data table, so they're tested outside WoW.
local _, ns = ...

local ItemDB = {}
ns.ItemDB = ItemDB

local DATA_ADDON = "BagChecker_Data"
local DEFAULT_LIMIT = 20

local data          -- the BagChecker_ItemDB table, once loaded
local byName        -- lowercase name -> index into data arrays
local attempted = false

local function Trim(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- In WoW: load the data addon (if needed) and return its global table.
local function DefaultLoader()
    if not _G.BagChecker_ItemDB then
        local loadAddOn = (C_AddOns and C_AddOns.LoadAddOn) or _G.LoadAddOn
        if loadAddOn then
            loadAddOn(DATA_ADDON)
        end
    end
    return _G.BagChecker_ItemDB
end

local loader = DefaultLoader

-- Test hooks: supply data directly, or a loader in place of LoadAddOn.
function ItemDB.SetData(newData)
    data, byName = newData, nil
    attempted = newData ~= nil
end

function ItemDB.SetLoader(fn)
    loader = fn
    data, byName, attempted = nil, nil, false
end

local function Index()
    if not byName and data then
        byName = {}
        for i, name in ipairs(data.names) do
            byName[name] = i
        end
    end
    return byName
end

-- Loads the database on first call. Returns true when data is available.
-- A failed load isn't retried this session.
function ItemDB.Ensure()
    if not attempted then
        attempted = true
        data = loader()
        byName = nil
    end
    return data ~= nil
end

-- Exact name match, case-insensitive. Returns the primary item ID or nil.
function ItemDB.FindExact(name)
    if not data or type(name) ~= "string" then
        return nil
    end
    local index = Index()
    local i = index[Trim(name):lower()]
    return i and data.ids[i] or nil
end

-- Items whose name contains query (plain text, case-insensitive): names
-- starting with it first, then the rest, each alphabetically.
-- Returns { { id = n, name = "In-game Name" }, ... }, at most limit long.
function ItemDB.Search(query, limit)
    local results = {}
    if not data or type(query) ~= "string" then
        return results
    end
    query = Trim(query):lower()
    if query == "" then
        return results
    end
    limit = limit or DEFAULT_LIMIT

    local others = {}
    for i, name in ipairs(data.names) do
        local at = name:find(query, 1, true)
        if at == 1 then
            results[#results + 1] = { id = data.ids[i], name = data.display[i] }
            if #results >= limit then
                return results
            end
        elseif at then
            others[#others + 1] = i
        end
    end
    for _, i in ipairs(others) do
        if #results >= limit then
            break
        end
        results[#results + 1] = { id = data.ids[i], name = data.display[i] }
    end
    return results
end
