-- Thin adapter over C_Item: names, icons, bag counts, and async loading.
-- Names aren't stored in BagCheckerDB; they come from the client cache, which
-- may not hold an item until we ask the server for it.
local _, ns = ...

local ItemCache = {}
ns.ItemCache = ItemCache

local QUESTION_MARK_ICON = 134400   -- Interface\Icons\INV_Misc_QuestionMark

local requested = {}    -- itemID -> true while a load is pending
local failed = {}       -- itemID -> true if the server has no such item
local listeners = {}

-- Returns the item's name, or nil while it loads (a load is requested).
function ItemCache.NameOf(id)
    local name = C_Item.GetItemNameByID(id)
    if name then
        return name
    end
    if failed[id] then
        return "Unknown item #" .. id
    end
    if not requested[id] then
        requested[id] = true
        C_Item.RequestLoadItemDataByID(id)
    end
    return nil
end

function ItemCache.IconOf(id)
    return C_Item.GetItemIconByID(id) or QUESTION_MARK_ICON
end

-- Bags only (no bank), per the spec.
function ItemCache.CountOf(id)
    return C_Item.GetItemCount(id) or 0
end

-- Finds an item ID by exact name (case-insensitive). Checks the bags first,
-- then the bundled item database (loading BagChecker_Data on first use), then
-- the client's item cache for items newer than the database. Returns nil
-- when not found.
function ItemCache.FindByName(name)
    local wanted = name:lower()
    local lastBag = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    for bag = 0, lastBag do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local id = C_Container.GetContainerItemID(bag, slot)
            if id then
                local itemName = C_Item.GetItemNameByID(id)
                if itemName and itemName:lower() == wanted then
                    return id
                end
            end
        end
    end
    if ns.ItemDB.Ensure() then
        local id = ns.ItemDB.FindExact(name)
        if id then
            return id
        end
    end
    if C_Item.GetItemInfoInstant then
        local id = C_Item.GetItemInfoInstant(name)
        if id then
            return id
        end
    end
    local _, link = C_Item.GetItemInfo(name)
    if link then
        return tonumber(link:match("|Hitem:(%d+)"))
    end
    return nil
end

-- fn() is called (at most once per frame) after requested items load.
function ItemCache.OnLoaded(fn)
    listeners[#listeners + 1] = fn
end

local notifyQueued = false

local function Notify()
    notifyQueued = false
    for _, fn in ipairs(listeners) do
        fn()
    end
end

function ItemCache.Init()
    ns.RegisterEvent("ITEM_DATA_LOAD_RESULT", function(itemID, success)
        if not requested[itemID] then
            return
        end
        requested[itemID] = nil
        if not success then
            failed[itemID] = true
        end
        if not notifyQueued then
            notifyQueued = true
            C_Timer.After(0, Notify)
        end
    end)
end
