-- Thin adapter over C_Item: names, icons, bag counts, and async loading.
-- Names aren't stored in BagCheckDB; they come from the client cache, which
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
