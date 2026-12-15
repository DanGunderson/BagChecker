-- Task 1: in-game probe for APIs and frames the spec could not verify.
-- /bc probe       print a report and start echoing bag show/hide
-- /bc probe off   stop echoing
local _, ns = ...

local Probe = {}
ns.Probe = Probe

local HEARTHSTONE_ID = 6948
local MAX_CONTAINER_FRAMES = 13

local echo = false
local hooked = false

local function Mark(ok)
    return ok and "|cff00ff00present|r" or "|cffff4040MISSING|r"
end

local function Line(label, ok, extra)
    print(("  %s: %s%s"):format(label, Mark(ok), extra and ("  " .. extra) or ""))
end

local function HasField(tbl, key)
    return type(tbl) == "table" and type(tbl[key]) == "function"
end

local function IsEventValid(event)
    if C_EventUtils and C_EventUtils.IsEventValid then
        return C_EventUtils.IsEventValid(event)
    end
    -- Registering an unknown event errors on modern clients.
    local f = CreateFrame("Frame")
    local ok = pcall(f.RegisterEvent, f, event)
    f:UnregisterAllEvents()
    return ok
end

local function BagFrameNames()
    local names = { "ContainerFrameCombinedBags" }
    for i = 1, MAX_CONTAINER_FRAMES do
        names[#names + 1] = "ContainerFrame" .. i
    end
    return names
end

local function Where(frame)
    local left, top = frame:GetLeft(), frame:GetTop()
    if not left or not top then
        return "(no position)"
    end
    return ("left=%d top=%d width=%d"):format(math.floor(left), math.floor(top), math.floor(frame:GetWidth()))
end

local function InstallHooks()
    if hooked then
        return
    end
    hooked = true

    for _, name in ipairs(BagFrameNames()) do
        local frame = _G[name]
        if frame and frame.HookScript then
            frame:HookScript("OnShow", function(self)
                if echo then
                    ns.Print("show:", name, Where(self))
                end
            end)
            frame:HookScript("OnHide", function()
                if echo then
                    ns.Print("hide:", name)
                end
            end)
        end
    end

    local funcs = {
        "OpenAllBags", "CloseAllBags", "ToggleAllBags",
        "OpenBag", "CloseBag", "ToggleBag", "ToggleBackpack",
    }
    for _, fname in ipairs(funcs) do
        if type(_G[fname]) == "function" then
            hooksecurefunc(fname, function(...)
                if echo then
                    local args = {}
                    for i = 1, select("#", ...) do
                        args[#args + 1] = tostring((select(i, ...)))
                    end
                    ns.Print("call:", fname .. "(" .. table.concat(args, ", ") .. ")")
                end
            end)
        end
    end

    for _, event in ipairs({ "BAG_OPEN", "BAG_CLOSED", "BAG_UPDATE_DELAYED" }) do
        if IsEventValid(event) then
            ns.RegisterEvent(event, function(...)
                if echo then
                    ns.Print("event:", event, ...)
                end
            end)
        end
    end
end

function Probe.Report()
    local version, build, _, interface = GetBuildInfo()
    ns.Print(("probe — client %s (build %s), interface %s, WOW_PROJECT_ID %s"):format(
        tostring(version), tostring(build), tostring(interface), tostring(WOW_PROJECT_ID)))

    print(" Bag frames:")
    local found = 0
    for i = 1, MAX_CONTAINER_FRAMES do
        if _G["ContainerFrame" .. i] then
            found = found + 1
        end
    end
    Line("ContainerFrameCombinedBags", _G.ContainerFrameCombinedBags ~= nil)
    Line("ContainerFrame1.." .. MAX_CONTAINER_FRAMES, found > 0,
        ("%d of %d exist"):format(found, MAX_CONTAINER_FRAMES))
    if C_CVar and C_CVar.GetCVarBool then
        print("  combinedBags setting: " .. tostring(C_CVar.GetCVarBool("combinedBags")))
    end

    print(" Item APIs:")
    for _, fn in ipairs({ "GetItemCount", "GetItemInfo", "GetItemIconByID", "GetItemNameByID",
        "RequestLoadItemDataByID", "IsItemDataCachedByID" }) do
        Line("C_Item." .. fn, HasField(C_Item, fn))
    end
    Line("global GetItemCount (expected missing)", type(_G.GetItemCount) == "function")
    Line("global GetItemInfo (expected missing)", type(_G.GetItemInfo) == "function")

    print(" Container APIs:")
    for _, fn in ipairs({ "GetContainerNumSlots", "GetContainerItemInfo", "GetContainerItemID" }) do
        Line("C_Container." .. fn, HasField(C_Container, fn))
    end

    print(" Events:")
    for _, event in ipairs({ "BAG_UPDATE_DELAYED", "ITEM_DATA_LOAD_RESULT", "BAG_OPEN", "BAG_CLOSED" }) do
        Line(event, IsEventValid(event))
    end

    print(" Live check (Hearthstone " .. HEARTHSTONE_ID .. "):")
    if HasField(C_Item, "GetItemCount") then
        local ok, count = pcall(C_Item.GetItemCount, HEARTHSTONE_ID)
        print("  C_Item.GetItemCount -> " .. (ok and tostring(count) or ("error: " .. tostring(count))))
    end
    if HasField(C_Item, "GetItemIconByID") then
        local ok, icon = pcall(C_Item.GetItemIconByID, HEARTHSTONE_ID)
        print("  C_Item.GetItemIconByID -> " .. (ok and tostring(icon) or ("error: " .. tostring(icon))))
    end
    if HasField(C_Item, "GetItemInfo") then
        local ok, name = pcall(C_Item.GetItemInfo, HEARTHSTONE_ID)
        print("  C_Item.GetItemInfo name -> " .. (ok and tostring(name) or ("error: " .. tostring(name))))
    end

    InstallHooks()
    echo = true
    ns.Print("echo ON: open/close your bags (B, and single bag slots). /bc probe off to stop.")
end

-- /bc probe frames: run with bags open. Lists visible Baganator/Bagnon frames
-- and shows which frame BagChecker would dock to.
local MAX_FRAME_LINES = 40

function Probe.Frames()
    ns.Print("probe frames — Baganator loaded: " .. tostring(_G.Baganator ~= nil)
        .. ", Bagnon loaded: " .. tostring(_G.Bagnon ~= nil))
    -- Look frames up by global name: walking all frames would touch other
    -- addons' frames, and some throw taint errors for any method call.
    local names = {}
    for name, value in pairs(_G) do
        if type(name) == "string" and type(value) == "table" and type(value.GetObjectType) == "function" then
            local lower = name:lower()
            if lower:find("baganator") or lower:find("bagnon") then
                names[#names + 1] = name
            end
        end
    end
    table.sort(names)
    local shown = 0
    for _, name in ipairs(names) do
        local frame = _G[name]
        if not (frame.IsForbidden and frame:IsForbidden()) and frame.IsVisible and frame:IsVisible() then
            shown = shown + 1
            if shown <= MAX_FRAME_LINES then
                local parent = frame:GetParent()
                local ok, parentName = pcall(function() return parent and parent:GetName() end)
                print(("  %s  %dx%d  parent=%s  match=%s"):format(
                    name, math.floor(frame:GetWidth() or 0), math.floor(frame:GetHeight() or 0),
                    tostring(ok and parentName or "?"), tostring(ns.BagHook.IsAddonBagName(name))))
            end
        end
    end
    if shown > MAX_FRAME_LINES then
        print(("  ...and %d more"):format(shown - MAX_FRAME_LINES))
    end
    print(("  %d visible Baganator/Bagnon frames"):format(shown))
    local target = ns.BagHook.FindOpenBag(true)
    print("  BagChecker would dock to: " .. tostring(target and target:GetName()))
end

ns.commands.probe = function(arg)
    if arg == "frames" then
        Probe.Frames()
    elseif arg == "off" then
        echo = false
        ns.Print("echo OFF.")
    else
        Probe.Report()
    end
end
