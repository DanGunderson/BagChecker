-- Detects whether bags are open and where the panel should dock.
-- Works with Blizzard bags, with the Combined Bags setting on
-- (ContainerFrameCombinedBags) or off (ContainerFrame1..N), and with the
-- Baganator and Bagnon addons. We never modify other frames: we post-hook the
-- global bag functions, then read frame visibility and position.
local _, ns = ...

local BagHook = {}
ns.BagHook = BagHook

local MAX_CONTAINER_FRAMES = 13
local COLUMN_TOLERANCE = 2      -- px: frames this close horizontally share a column
local POLL_INTERVAL = 0.2       -- s: re-check while the panel is shown
local RESCAN_INTERVAL = 1       -- s: min gap between scans for addon bag windows

local BAG_FUNCTIONS = {
    "ToggleBackpack", "ToggleBag", "ToggleAllBags",
    "OpenBag", "OpenAllBags", "OpenBackpack",
    "CloseBag", "CloseAllBags", "CloseBackpack",
}

-- Pure: is this the name of a bag addon's inventory (not bank) window?
function BagHook.IsAddonBagName(name)
    if type(name) ~= "string" then
        return false
    end
    if name:find("^Baganator_") then
        return name:find("Backpack") ~= nil
    end
    if name:find("^Bagnon") then
        return name:lower():find("inventory") ~= nil
    end
    return false
end

-- Pure: the largest shown, positioned addon frame. The main window is the
-- largest of the frames whose names match (search boxes etc. also match).
local function PickAddonTarget(addonFrames)
    local best, bestArea
    for _, frame in ipairs(addonFrames or {}) do
        if frame:IsVisible() and frame:GetLeft() and frame:GetTop() then
            local area = (frame:GetWidth() or 0) * (frame:GetHeight() or 0)
            if not best or area > bestArea then
                best, bestArea = frame, area
            end
        end
    end
    return best
end

-- Pure: pick the frame to dock against. Prefers the combined bag; then the
-- leftmost shown bag, taking the top one when several share that column;
-- then a Baganator/Bagnon window.
function BagHook.PickDockTarget(combined, frames, addonFrames)
    if combined and combined:IsVisible() then
        return combined
    end
    local best, bestLeft, bestTop
    for _, frame in ipairs(frames) do
        if frame:IsVisible() then
            local left, top = frame:GetLeft(), frame:GetTop()
            if left and top then
                local better = not best
                    or left < bestLeft - COLUMN_TOLERANCE
                    or (math.abs(left - bestLeft) <= COLUMN_TOLERANCE and top > bestTop)
                if better then
                    best, bestLeft, bestTop = frame, left, top
                end
            end
        end
    end
    return best or PickAddonTarget(addonFrames)
end

-- Pure: dock on the right instead when the panel would leave the screen.
function BagHook.ShouldFlip(targetLeft, panelWidth)
    return targetLeft - panelWidth < 0
end

-- Pure: what /bc show (show = true) and /bc hide do. Both set the
-- remembered hidden flag. Show also floats the panel when bags are closed;
-- hide also closes a floating panel.
function BagHook.ShowHidePlan(show, standalone, bagsOpen)
    local float
    if show and not standalone and not bagsOpen then
        float = "open"
    elseif not show and standalone then
        float = "close"
    end
    return { hidden = not show, float = float }
end

-- Pure: what /bc toggle does. A floating panel closes first ("unfloat"); with
-- bags open it hides or shows the docked panel; with bags closed it floats
-- the panel (for setups whose bags we can't see).
function BagHook.ToggleAction(standalone, bagsOpen, hidden)
    if standalone then
        return "unfloat"
    end
    if bagsOpen then
        return hidden and "show" or "hide"
    end
    return "float"
end

local individualFrames

local function GetFrames()
    if not individualFrames then
        individualFrames = {}
        for i = 1, MAX_CONTAINER_FRAMES do
            local frame = _G["ContainerFrame" .. i]
            if frame then
                individualFrames[#individualFrames + 1] = frame
            end
        end
    end
    return _G.ContainerFrameCombinedBags, individualFrames
end

-- Pure: collect bag addon windows from a table of globals (_G in WoW).
-- Named frames are globals, so matching on the global name means we never
-- call a method on any other addon's frame: some (e.g. XPerl's) throw a
-- taint error even for GetName or IsForbidden.
function BagHook.CollectAddonFrames(globals)
    local found = {}
    for name, value in pairs(globals) do
        if type(name) == "string" and BagHook.IsAddonBagName(name) and type(value) == "table"
            and type(value.GetObjectType) == "function"
            and not (value.IsForbidden and value:IsForbidden()) then
            found[#found + 1] = value
        end
    end
    return found
end

-- Pure: only scan the globals when a bag addon is loaded and we haven't
-- found its windows yet. Without this, every bag close would trigger a scan.
function BagHook.ShouldScan(cachedCount, bagAddonLoaded)
    return bagAddonLoaded and cachedCount == 0
end

local BAG_ADDONS = { "Baganator", "Bagnon" }

local function IsBagAddonLoaded()
    local isLoaded = C_AddOns and C_AddOns.IsAddOnLoaded
    if not isLoaded then
        return false
    end
    for _, name in ipairs(BAG_ADDONS) do
        if isLoaded(name) then
            return true
        end
    end
    return false
end

-- Bag addons create their windows lazily, so scan for them on demand and
-- cache what we find. Scans are throttled; they walk every global.
local addonFrames = {}
local lastScan = -math.huge

local function ScanAddonFrames()
    local now = GetTime()
    if now - lastScan < RESCAN_INTERVAL then
        return
    end
    lastScan = now
    addonFrames = BagHook.CollectAddonFrames(_G)
end

function BagHook.FindOpenBag(allowScan)
    local combined, frames = GetFrames()
    local target = BagHook.PickDockTarget(combined, frames, addonFrames)
    if not target and allowScan and BagHook.ShouldScan(#addonFrames, IsBagAddonLoaded()) then
        ScanAddonFrames()
        target = BagHook.PickDockTarget(combined, frames, addonFrames)
    end
    return target
end

-- Re-evaluate bag state and tell the checklist to dock or hide. Only
-- bag-function calls (allowScan) may trigger a scan; the poll never does.
function BagHook.Update(allowScan)
    local target = BagHook.FindOpenBag(allowScan)
    if target then
        ns.Checklist.DockTo(target)
    else
        ns.Checklist.OnBagsClosed()
    end
end

-- Bag frames show and lay out during or just after these calls, so check on
-- the next frame rather than immediately.
local function UpdateWithScan()
    BagHook.Update(true)
end

local function QueueUpdate()
    C_Timer.After(0, UpdateWithScan)
end

function BagHook.Init()
    for _, fname in ipairs(BAG_FUNCTIONS) do
        if type(_G[fname]) == "function" then
            hooksecurefunc(fname, QueueUpdate)
        end
    end
    ns.RegisterEvent("BAG_OPEN", QueueUpdate)
    ns.RegisterEvent("BAG_CLOSED", QueueUpdate)

    -- Safety net while the panel or its tab is visible: catches bags closed
    -- by Escape or other paths that skip the functions above, and bags
    -- re-flowing when more open.
    local elapsed = 0
    local function Poll(_, dt)
        elapsed = elapsed + dt
        if elapsed >= POLL_INTERVAL then
            elapsed = 0
            BagHook.Update(false)
        end
    end
    ns.Checklist.frame:HookScript("OnUpdate", Poll)
    ns.Checklist.tab:HookScript("OnUpdate", Poll)
end
