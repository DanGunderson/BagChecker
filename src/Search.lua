-- Search for the Add window: bag contents + the bundled item database, or a
-- single item from a link or ID. ParseInput, Filter and Merge are pure.
local _, ns = ...

local Search = {}
ns.Search = Search

local DEFAULT_LIMIT = 50

local function Trim(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- An item link (any colour code), "item:12345[:...]" or a bare "12345".
-- Returns the item ID, or nil if the text is a name or junk.
function Search.ParseInput(text)
    if type(text) ~= "string" then
        return nil
    end
    local id = text:match("|Hitem:(%d+)")
    if not id then
        text = Trim(text)
        id = text:match("^item:(%d+)") or text:match("^(%d+)$")
    end
    id = tonumber(id)
    if id and id > 0 then
        return id
    end
    return nil
end

-- Items whose name contains query (plain text, case-insensitive), in the
-- original order. An empty query keeps everything with a name.
function Search.Filter(items, query)
    query = Trim(query or ""):lower()
    local out = {}
    for _, item in ipairs(items) do
        if item.name and (query == "" or item.name:lower():find(query, 1, true)) then
            out[#out + 1] = item
        end
    end
    return out
end

-- Bag matches first (marked inBags), then database matches not already
-- listed, up to limit.
function Search.Merge(bagItems, dbItems, limit)
    local out, seen = {}, {}
    for _, item in ipairs(bagItems) do
        if #out >= limit then
            return out
        end
        seen[item.id] = true
        out[#out + 1] = { id = item.id, name = item.name, inBags = true }
    end
    for _, item in ipairs(dbItems) do
        if #out >= limit then
            break
        end
        if not seen[item.id] then
            seen[item.id] = true
            out[#out + 1] = { id = item.id, name = item.name }
        end
    end
    return out
end

-- WoW adapter: unique items in the bags, sorted by name. Items whose name
-- isn't cached yet get one requested and show up on a later refresh.
function Search.BagItems()
    local items, seen = {}, {}
    local lastBag = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    for bag = 0, lastBag do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local id = C_Container.GetContainerItemID(bag, slot)
            if id and not seen[id] then
                seen[id] = true
                local name = ns.ItemCache.NameOf(id)
                if name then
                    items[#items + 1] = { id = id, name = name }
                end
            end
        end
    end
    table.sort(items, function(a, b) return a.name < b.name end)
    return items
end

-- What the Add window shows for the search box text. A link or ID gives that
-- one item (name may be nil while it loads); otherwise bag items and
-- database items matching the text. An empty box lists the bags only.
function Search.Run(text, bagItems, limit)
    limit = limit or DEFAULT_LIMIT
    local id = Search.ParseInput(text)
    if id then
        return { { id = id, name = ns.ItemCache.NameOf(id) } }
    end
    local query = Trim(text or "")
    local dbItems = {}
    if query ~= "" and ns.ItemDB.Ensure() then
        dbItems = ns.ItemDB.Search(query, limit)
    end
    return Search.Merge(Search.Filter(bagItems, query), dbItems, limit)
end
