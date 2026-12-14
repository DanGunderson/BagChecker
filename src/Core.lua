local ADDON_NAME, ns = ...

ns.PREFIX = "|cff33ff99BagCheck|r"

function ns.Print(...)
    print(ns.PREFIX, ...)
end

-- Slash commands: other files register handlers in ns.commands;
-- Commands.Run (Commands.lua) routes /bc to them and shows help.
ns.commands = {}

SLASH_BAGCHECK1 = "/bc"
SLASH_BAGCHECK2 = "/bagcheck"
SlashCmdList.BAGCHECK = function(msg)
    ns.Commands.Run(msg)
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

-- One line in chat at login (and after /reload) so players know BagCheck
-- is on and where its commands are. Chat is ready by PLAYER_LOGIN.
ns.RegisterEvent("PLAYER_LOGIN", function()
    local getMeta = C_AddOns and C_AddOns.GetAddOnMetadata
    local version = getMeta and getMeta(ADDON_NAME, "Version")
    ns.Print(ns.Commands.LoginMessage(version))
end)
