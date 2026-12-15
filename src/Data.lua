-- Pure data layer over the per-character BagCheckerDB. No frames, no C_ APIs.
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
    -- Panel settings (added 2026-12-13): older saves get the defaults.
    if type(saved.panel) ~= "table" then
        saved.panel = {}
    end
    saved.panel.hidden = saved.panel.hidden == true
    if not Data.IsValidPos(saved.panel.pos) then
        saved.panel.pos = nil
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

-- Checks a new list name. Returns the trimmed name, or nil plus a reason.
local function CheckName(name)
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
    return name
end

local function IndexOfList(name)
    local lower = name:lower()
    for i, list in ipairs(db.lists) do
        if list:lower() == lower then
            return i
        end
    end
end

-- Renames a list in place (keeping its position) and in every item.
-- Returns the new name, or nil plus "missing", "empty", "reserved" or "exists".
function Data.RenameList(oldName, newName)
    local index = type(oldName) == "string" and IndexOfList(oldName)
    if not index then
        return nil, "missing"
    end
    local clean, reason = CheckName(newName)
    if not clean then
        return nil, reason
    end
    local old = db.lists[index]
    local other = IndexOfList(clean)
    if other and other ~= index then
        return nil, "exists"
    end
    db.lists[index] = clean
    for _, item in pairs(db.items) do
        if item.lists[old] then
            item.lists[old] = nil
            item.lists[clean] = true
        end
    end
    return clean
end

local function ListHasItems(list)
    for _, item in pairs(db.items) do
        if item.lists[list] then
            return true
        end
    end
    return false
end

-- Index of the list next to index in direction dir (-1 up, 1 down), or nil.
-- With skipEmpty, lists with no items are passed over, as the checklist
-- doesn't show them.
local function NeighbourIndex(index, dir, skipEmpty)
    local i = index + dir
    while db.lists[i] do
        if not skipEmpty or ListHasItems(db.lists[i]) then
            return i
        end
        i = i + dir
    end
end

function Data.CanMoveList(name, dir, skipEmpty)
    local index = type(name) == "string" and IndexOfList(name)
    return index and NeighbourIndex(index, dir, skipEmpty) ~= nil or false
end

-- Moves a list up (dir -1) or down (dir 1), past the next list (with
-- skipEmpty, the next list that has items). Returns true, or false plus
-- "missing" or "edge".
function Data.MoveList(name, dir, skipEmpty)
    local index = type(name) == "string" and IndexOfList(name)
    if not index then
        return false, "missing"
    end
    local target = NeighbourIndex(index, dir, skipEmpty)
    if not target then
        return false, "edge"
    end
    local list = table.remove(db.lists, index)
    table.insert(db.lists, target, list)
    return true
end

-- Sorts the lists A-Z, ignoring case. Moving them afterwards still works.
function Data.SortLists()
    table.sort(db.lists, function(a, b)
        local la, lb = a:lower(), b:lower()
        if la ~= lb then
            return la < lb
        end
        return a < b
    end)
end

-- True when set holds exactly one key, and it's key.
local function OnlyKey(set, key)
    return set[key] == true and next(set, key) == nil and next(set) == key
end

local function IsGeneral(name)
    return type(name) == "string" and name:lower() == Data.GENERAL:lower()
end

-- Item IDs whose only list is this one (sorted). Deleting the list would
-- leave them in General, or remove them. For General: the items with no list.
function Data.ItemsOnlyIn(name)
    local ids = {}
    local general = IsGeneral(name)
    local index = not general and type(name) == "string" and IndexOfList(name)
    if not general and not index then
        return ids
    end
    local list = index and db.lists[index]
    for id, item in pairs(db.items) do
        if (general and next(item.lists) == nil) or (list and OnlyKey(item.lists, list)) then
            ids[#ids + 1] = id
        end
    end
    table.sort(ids)
    return ids
end

-- General isn't a stored list, just the items with no list: "deleting" it
-- stops tracking them. Returns how many were removed.
function Data.ClearGeneral()
    local ids = Data.ItemsOnlyIn(Data.GENERAL)
    for _, id in ipairs(ids) do
        db.items[id] = nil
    end
    return #ids
end

-- Deletes a list and takes it off every item. Items left with no list go to
-- General, or are removed when removeItems is true.
function Data.DeleteList(name, removeItems)
    local index = type(name) == "string" and IndexOfList(name)
    if not index then
        return false, "missing"
    end
    local list = table.remove(db.lists, index)
    for id, item in pairs(db.items) do
        if item.lists[list] then
            item.lists[list] = nil
            if removeItems and next(item.lists) == nil then
                db.items[id] = nil
            end
        end
    end
    return true
end

-- Panel settings: { hidden = bool, pos = { point, relPoint, x, y } or nil }.
function Data.GetPanel()
    local panel = { hidden = db.panel.hidden }
    if db.panel.pos then
        panel.pos = CopyArray(db.panel.pos)
    end
    return panel
end

function Data.SetPanelHidden(hidden)
    db.panel.hidden = hidden == true
end

local function IsFiniteNumber(n)
    return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

-- A saved spot: { point, relativePoint, x, y } on UIParent.
function Data.IsValidPos(pos)
    return type(pos) == "table" and type(pos[1]) == "string" and type(pos[2]) == "string"
        and IsFiniteNumber(pos[3]) and IsFiniteNumber(pos[4])
end

-- Saves the panel's spot, or clears it with nil. Returns false, changing
-- nothing, for a malformed spot.
function Data.SetPanelPos(pos)
    if pos ~= nil and not Data.IsValidPos(pos) then
        return false
    end
    db.panel.pos = pos and CopyArray(pos) or nil
    return true
end

-- Returns the canonical list name, or nil plus a reason.
function Data.AddList(name)
    local reason
    name, reason = CheckName(name)
    if not name then
        return nil, reason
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
