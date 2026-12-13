-- Pure data layer over the per-character BagCheckDB. No frames, no C_ APIs.
local _, ns = ...

local Data = {}
ns.Data = Data

Data.VERSION = 1
Data.GENERAL = "General"
-- Suggestions offered in the Add window; never created automatically.
local PRESETS = {
    raids = { "Barrow Deeps", "Hyjal Summit", "Onyxia's Lair" },
    professions = {
        "Alchemy", "Blacksmithing", "Cooking", "Enchanting", "Engineering", "First Aid",
        "Fishing", "Herbalism", "Leatherworking", "Mining", "Skinning", "Tailoring",
    },
}

local db

local function Trim(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function FindList(name)
    local lower = name:lower()
    for _, list in ipairs(db.lists) do
        if list:lower() == lower then
            return list
        end
    end
end

local function CopyArray(a)
    local copy = {}
    for i, v in ipairs(a) do
        copy[i] = v
    end
    return copy
end

local function IsValidID(id)
    return type(id) == "number" and id > 0 and id == math.floor(id)
end

local function CleanMin(min)
    min = math.floor(tonumber(min) or 1)
    if min < 1 then
        min = 1
    end
    return min
end

-- Copies the caller's list set, mapping names to their canonical spelling
-- and creating lists that don't exist yet. Invalid names are dropped.
local function CleanLists(listSet)
    local clean = {}
    for name, on in pairs(listSet or {}) do
        if on and type(name) == "string" then
            local canonical = Data.AddList(name)
            if canonical then
                clean[canonical] = true
            end
        end
    end
    return clean
end

local function CopySet(s)
    local copy = {}
    for k, v in pairs(s) do
        copy[k] = v
    end
    return copy
end

function Data.Init(saved)
    if type(saved) ~= "table" then
        saved = {}
    end
    saved.version = saved.version or Data.VERSION
    if type(saved.lists) ~= "table" then
        saved.lists = {}
    end
    if type(saved.items) ~= "table" then
        saved.items = {}
    end
    db = saved
    return db
end

function Data.GetPresets()
    return { raids = CopyArray(PRESETS.raids), professions = CopyArray(PRESETS.professions) }
end

-- Presets not yet added as lists, for the Add window's preset menu.
function Data.GetUnusedPresets()
    local unused = {}
    for group, names in pairs(PRESETS) do
        unused[group] = {}
        for _, name in ipairs(names) do
            if not FindList(name) then
                table.insert(unused[group], name)
            end
        end
    end
    return unused
end

-- The Add window's minimum box: a whole number of 1 or more, else nil.
function Data.ParseMin(text)
    local n = tonumber(type(text) == "string" and Trim(text) or nil)
    if n and n >= 1 and n == math.floor(n) then
        return n
    end
    return nil
end

function Data.GetLists()
    return CopyArray(db.lists)
end

-- Returns the canonical list name, or nil plus a reason.
function Data.AddList(name)
    if type(name) ~= "string" then
        return nil, "invalid"
    end
    name = Trim(name)
    if name == "" then
        return nil, "empty"
    end
    if name:lower() == Data.GENERAL:lower() then
        return nil, "reserved"
    end
    local existing = FindList(name)
    if existing then
        return existing
    end
    db.lists[#db.lists + 1] = name
    return name
end

function Data.IsTracked(id)
    return db.items[id] ~= nil
end

function Data.GetItem(id)
    local item = db.items[id]
    if not item then
        return nil
    end
    return { min = item.min, lists = CopySet(item.lists) }
end

function Data.AddItem(id, min, listSet)
    if not IsValidID(id) then
        return false, "invalid"
    end
    if db.items[id] then
        return false, "exists"
    end
    db.items[id] = { min = CleanMin(min), lists = CleanLists(listSet) }
    return true
end

function Data.UpdateItem(id, min, listSet)
    if not db.items[id] then
        return false, "missing"
    end
    db.items[id] = { min = CleanMin(min), lists = CleanLists(listSet) }
    return true
end

function Data.RemoveItem(id)
    if not db.items[id] then
        return false
    end
    db.items[id] = nil
    return true
end

-- Returns { { name = "Hyjal Summit", itemIDs = { ... } }, ... } in list
-- creation order, skipping lists with no items, with General last. nameOf(id) is an
-- optional lookup used to sort items by name; unknown names sort by ID after
-- named items.
function Data.GetSections(nameOf)
    local byList, general = {}, {}
    for id, item in pairs(db.items) do
        if next(item.lists) == nil then
            general[#general + 1] = id
        else
            for list in pairs(item.lists) do
                byList[list] = byList[list] or {}
                table.insert(byList[list], id)
            end
        end
    end

    local function Compare(a, b)
        local na, nb = nameOf and nameOf(a), nameOf and nameOf(b)
        if na and nb and na ~= nb then
            return na < nb
        end
        if na and not nb then
            return true
        end
        if nb and not na then
            return false
        end
        return a < b
    end

    local sections = {}
    for _, list in ipairs(db.lists) do
        local ids = byList[list]
        if ids then
            table.sort(ids, Compare)
            sections[#sections + 1] = { name = list, itemIDs = ids }
        end
    end
    if #general > 0 then
        table.sort(general, Compare)
        sections[#sections + 1] = { name = Data.GENERAL, itemIDs = general }
    end
    return sections
end
