local ADDON_NAME, ns = ...

ns.PREFIX = "|cff33ff99BagCheck|r"

function ns.Print(...)
    print(ns.PREFIX, ...)
end

-- Slash command dispatch: other files register handlers in ns.commands.
ns.commands = {}

local function ShowHelp()
    ns.Print("commands:")
    print("  /bc  hide or show the checklist (bags closed: a floating checklist)")
    for name in pairs(ns.commands) do
        print("  /bc " .. name)
    end
end

SLASH_BAGCHECK1 = "/bc"
SLASH_BAGCHECK2 = "/bagcheck"
SlashCmdList.BAGCHECK = function(msg)
    local cmd, rest = strtrim(msg or ""):match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    if cmd == "" then
        ns.Checklist.Toggle()
        return
    end
    local handler = ns.commands[cmd]
    if handler then
        handler(rest)
    else
        ShowHelp()
    end
end

-- Event dispatch: any number of handlers per event.
ns.events = {}
local eventFrame = CreateFrame("Frame")
ns.eventFrame = eventFrame

function ns.RegisterEvent(event, handler)
    if not ns.events[event] then
        ns.events[event] = {}
        eventFrame:RegisterEvent(event)
    end
    table.insert(ns.events[event], handler)
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local handlers = ns.events[event]
    if handlers then
        for _, handler in ipairs(handlers) do
            handler(...)
        end
    end
end)

ns.RegisterEvent("ADDON_LOADED", function(name)
    if name ~= ADDON_NAME then
        return
    end
    -- SavedVariables are available from ADDON_LOADED onward.
    BagCheckDB = ns.Data.Init(BagCheckDB)
    ns.ItemCache.Init()
    ns.Checklist.Create()
    ns.BagHook.Init()
end)
