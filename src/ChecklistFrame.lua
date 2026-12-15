-- The checklist panel. Docks beside the open bags, or floats when toggled
-- with /bc toggle or /bc show (fallback for setups without Blizzard bags).
local _, ns = ...

local Checklist = {}
ns.Checklist = Checklist

local WIDTH = 240
local MIN_HEIGHT = 110
local MAX_HEIGHT = 480
local PADDING = 10
local GAP = 2           -- px between panel and bag frame
local TAB_WIDTH = 76
local TAB_HEIGHT = 24
local LIST_TOP = 62     -- px from panel top to the first row (title + Add button)
local LIST_WIDTH = WIDTH - PADDING * 2
local HEADER_HEIGHT = 18
local ROW_HEIGHT = 20
local ICON_SIZE = 16
local SCROLL_STEP = ROW_HEIGHT * 2

local BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local standalone = false
local dockedTo, dockedFlipped       -- what the tab (and a docked panel) hang on
local panelAnchor, panelFlipped     -- the bag frame, "saved", or nil (not placed)

local function OnAddClicked()
    if ns.AddFrame and ns.AddFrame.Open then
        ns.AddFrame.Open()
    else
        ns.Print("The Add window is coming in a later build.")
    end
end

function Checklist.Create()
    local f = CreateFrame("Frame", "BagCheckerPanel", UIParent, "BackdropTemplate")
    f:SetSize(WIDTH, MIN_HEIGHT)
    f:SetBackdrop(BACKDROP)
    f:SetBackdropColor(0, 0, 0, 0.85)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:Hide()

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", PADDING, -PADDING)
    f.title:SetText("BagChecker")

    -- Floating: closes the panel. Docked: hides it, leaving the tab.
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", -2, -2)
    f.close:SetScript("OnClick", function()
        if standalone then
            Checklist.HideStandalone()
        else
            Checklist.SetHidden(true)
        end
    end)

    f.addButton = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.addButton:SetSize(WIDTH - PADDING * 2, 22)
    f.addButton:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -8)
    f.addButton:SetText("Add item")
    f.addButton:SetScript("OnClick", OnAddClicked)

    f.emptyHint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.emptyHint:SetPoint("TOP", f.addButton, "BOTTOM", 0, -16)
    f.emptyHint:SetText("Nothing tracked yet.")

    -- Scrolls with the mouse wheel; no scrollbar template, to avoid
    -- depending on templates that may differ on Forever.
    f.scroll = CreateFrame("ScrollFrame", nil, f)
    f.scroll:SetPoint("TOPLEFT", PADDING, -LIST_TOP)
    f.scroll:SetPoint("BOTTOMRIGHT", -PADDING, PADDING)
    f.scroll:EnableMouseWheel(true)
    f.scroll:SetScript("OnMouseWheel", function(self, delta)
        local offset = self:GetVerticalScroll() - delta * SCROLL_STEP
        offset = math.max(0, math.min(offset, self:GetVerticalScrollRange()))
        self:SetVerticalScroll(offset)
    end)
    f.content = CreateFrame("Frame", nil, f.scroll)
    f.content:SetSize(LIST_WIDTH, 1)
    f.scroll:SetScrollChild(f.content)

    -- Title bar: drag to move (the spot is remembered), right-click for
    -- Dock to bags. Stops short of the X button.
    f.titleBar = CreateFrame("Button", nil, f)
    f.titleBar:SetPoint("TOPLEFT", 4, -4)
    f.titleBar:SetPoint("TOPRIGHT", -30, -4)
    f.titleBar:SetHeight(24)
    f.titleBar:RegisterForDrag("LeftButton")
    f.titleBar:RegisterForClicks("RightButtonUp")
    f.titleBar:SetScript("OnDragStart", function()
        ns.Menu.Hide()
        f:StartMoving()
    end)
    f.titleBar:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        Checklist.SavePosition()
    end)
    f.titleBar:SetScript("OnClick", function(self)
        ns.Menu.Show(self, "BagChecker", {
            { text = "Dock to bags", onClick = Checklist.ResetPosition },
        })
    end)
    f.titleBar:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("BagChecker")
        GameTooltip:AddLine("Drag to move. Right-click to dock to bags.", 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    f.titleBar:SetScript("OnLeave", function() GameTooltip:Hide() end)

    Checklist.frame = f
    Checklist.tab = Checklist.CreateTab()

    ns.RegisterEvent("BAG_UPDATE_DELAYED", function()
        if f:IsShown() then
            Checklist.Refresh()
        end
    end)
    ns.ItemCache.OnLoaded(function()
        if f:IsShown() then
            Checklist.Refresh()
        end
    end)
    return f
end

-- The small tab shown beside the bags while the docked panel is hidden.
-- Anchored to the bag window only; the bag frame itself is never touched.
function Checklist.CreateTab()
    local tab = CreateFrame("Button", "BagCheckerTab", UIParent, "BackdropTemplate")
    tab:SetSize(TAB_WIDTH, TAB_HEIGHT)
    tab:SetBackdrop(BACKDROP)
    tab:SetBackdropColor(0, 0, 0, 0.85)
    tab:SetClampedToScreen(true)
    tab:Hide()
    tab.text = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    tab.text:SetPoint("CENTER")
    tab.text:SetText("BagChecker")
    tab:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    tab:SetScript("OnClick", function() Checklist.SetHidden(false) end)
    tab:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Show BagChecker")
        GameTooltip:Show()
    end)
    tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return tab
end

-- Row widgets are pooled and reused across refreshes.
local headerPool, itemPool = {}, {}

-- Section headers are buttons so a list can be right-clicked (Rename, Move,
-- Sort, Delete). General's menu has only Delete.
local function Header_OnClick(self, button)
    if button == "RightButton" then
        ns.ListMenu.Open(self, self.listName, true)
    end
end

local function Header_OnEnter(self)
    local general = self.listName == ns.Data.GENERAL
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(self.listName)
    GameTooltip:AddLine(general and "Right-click to delete" or "Right-click to rename, move or delete",
        0.8, 0.8, 0.8)
    GameTooltip:Show()
end

local function GetHeader(i)
    local header = headerPool[i]
    if not header then
        header = CreateFrame("Button", nil, Checklist.frame.content)
        header:SetSize(LIST_WIDTH, HEADER_HEIGHT)
        header.text = header:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        header.text:SetPoint("LEFT")
        header.text:SetPoint("RIGHT")
        header.text:SetJustifyH("LEFT")
        header:RegisterForClicks("RightButtonUp")
        header:SetScript("OnClick", Header_OnClick)
        header:SetScript("OnEnter", Header_OnEnter)
        header:SetScript("OnLeave", function() GameTooltip:Hide() end)
        headerPool[i] = header
    end
    return header
end

local function ItemRow_OnEnter(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetItemByID(self.itemID)
    GameTooltip:Show()
end

local function ItemRow_OnLeave()
    GameTooltip:Hide()
end

---------------------------------------------------------------------------
-- Right-click menu on item rows: Edit / Remove.

local function ItemName(id)
    return ns.ItemCache.NameOf(id) or ("item #" .. id)
end

StaticPopupDialogs["BAGCHECKER_REMOVE_ITEM"] = {
    text = "Stop tracking %s?",
    button1 = "Remove",
    button2 = "Cancel",
    OnAccept = function(self, data)
        local id = data or self.data
        if id and ns.Data.RemoveItem(id) then
            ns.Print("Removed " .. ItemName(id) .. ".")
            Checklist.Refresh()
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

local function ItemRow_OnClick(self, button)
    if button ~= "RightButton" then
        return
    end
    local id = self.itemID
    ns.Menu.Show(self, ItemName(id), {
        { text = "Edit", onClick = function() ns.AddFrame.Open(id, true) end },
        { text = "Remove", onClick = function()
            StaticPopup_Show("BAGCHECKER_REMOVE_ITEM", ItemName(id), nil, id)
        end },
    })
end

local function GetItemRow(i)
    local row = itemPool[i]
    if not row then
        row = CreateFrame("Button", nil, Checklist.frame.content)
        row:SetSize(LIST_WIDTH, ROW_HEIGHT)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(ICON_SIZE, ICON_SIZE)
        row.icon:SetPoint("LEFT", 4, 0)
        row.count = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.count:SetPoint("RIGHT", -2, 0)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
        row.name:SetPoint("RIGHT", row.count, "LEFT", -6, 0)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        row:SetScript("OnEnter", ItemRow_OnEnter)
        row:SetScript("OnLeave", ItemRow_OnLeave)
        row:RegisterForClicks("RightButtonUp")
        row:SetScript("OnClick", ItemRow_OnClick)
        itemPool[i] = row
    end
    return row
end

local function HideFrom(pool, first)
    for i = first, #pool do
        pool[i]:Hide()
    end
end

function Checklist.Refresh()
    local f = Checklist.frame
    local Cache = ns.ItemCache
    local rows = ns.Rows.Build(ns.Data.GetSections(Cache.NameOf), ns.Data.GetItem, Cache.CountOf, Cache.NameOf)

    local y, headers, items = 0, 0, 0
    for _, row in ipairs(rows) do
        if row.kind == "header" then
            headers = headers + 1
            local header = GetHeader(headers)
            header:ClearAllPoints()
            header:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, -y - (headers > 1 and 4 or 0))
            header.listName = row.text
            header.text:SetText(row.text)
            header:Show()
            y = y + HEADER_HEIGHT + (headers > 1 and 4 or 0)
        else
            items = items + 1
            local widget = GetItemRow(items)
            local color = ns.Status.COLORS[row.status]
            widget.itemID = row.id
            widget:ClearAllPoints()
            widget:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, -y)
            widget.icon:SetTexture(Cache.IconOf(row.id))
            widget.icon:SetDesaturated(row.status == "missing")
            widget.name:SetText(row.name)
            widget.name:SetTextColor(color[1], color[2], color[3])
            widget.count:SetText(row.countText)
            widget.count:SetTextColor(color[1], color[2], color[3])
            widget:Show()
            y = y + ROW_HEIGHT
        end
    end
    HideFrom(headerPool, headers + 1)
    HideFrom(itemPool, items + 1)

    f.emptyHint:SetShown(#rows == 0)
    f.content:SetHeight(math.max(y, 1))
    local height = LIST_TOP + y + PADDING
    f:SetHeight(math.max(MIN_HEIGHT, math.min(height, MAX_HEIGHT)))
    if f.scroll:GetVerticalScroll() > f.scroll:GetVerticalScrollRange() then
        f.scroll:SetVerticalScroll(0)
    end
end

local function ApplySavedPos(pos)
    local f = Checklist.frame
    f:ClearAllPoints()
    f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    panelAnchor = "saved"
end

-- After a drag: remember the spot as the panel's top-left on UIParent, and
-- re-anchor there so it no longer hangs on the bag frame.
function Checklist.SavePosition()
    local f = Checklist.frame
    local left, top = f:GetLeft(), f:GetTop()
    if not left or not top then
        return
    end
    local pos = { "TOPLEFT", "BOTTOMLEFT", left, top }
    if ns.Data.SetPanelPos(pos) then
        ApplySavedPos(pos)
    end
    -- We save the spot ourselves; keep the client's layout cache out of it.
    f:SetUserPlaced(false)
end

-- Dock to bags / /bc reset: forget the saved spot.
function Checklist.ResetPosition()
    ns.Data.SetPanelPos(nil)
    panelAnchor = nil
    if standalone then
        local f = Checklist.frame
        f:ClearAllPoints()
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    else
        ns.BagHook.Update()
    end
end

function Checklist.DockTo(target)
    -- A panel the user floated with /bc toggle or /bc show stays put until
    -- they close it.
    if standalone then
        return
    end
    local f, tab = Checklist.frame, Checklist.tab
    local panel = ns.Data.GetPanel()
    local flip = ns.BagHook.ShouldFlip(target:GetLeft() or 0, WIDTH + GAP)
    -- The tab always sits beside the bags.
    if target ~= dockedTo or flip ~= dockedFlipped then
        tab:ClearAllPoints()
        if flip then
            tab:SetPoint("TOPLEFT", target, "TOPRIGHT", GAP, 0)
        else
            tab:SetPoint("TOPRIGHT", target, "TOPLEFT", -GAP, 0)
        end
        dockedTo, dockedFlipped = target, flip
    end
    -- The panel goes to its saved spot if it has one, else beside the bags.
    if panel.pos then
        if panelAnchor ~= "saved" then
            ApplySavedPos(panel.pos)
        end
    elseif panelAnchor ~= target or panelFlipped ~= flip then
        f:ClearAllPoints()
        if flip then
            f:SetPoint("TOPLEFT", target, "TOPRIGHT", GAP, 0)
        else
            f:SetPoint("TOPRIGHT", target, "TOPLEFT", -GAP, 0)
        end
        panelAnchor, panelFlipped = target, flip
    end
    if panel.hidden then
        if f:IsShown() then
            ns.Menu.Hide()
            f:Hide()
        end
        tab:Show()
    else
        tab:Hide()
        if not f:IsShown() then
            Checklist.Refresh()
            f:Show()
        end
    end
end

-- Hide (true) or show (false) the docked panel, remembered per character.
function Checklist.SetHidden(hidden)
    ns.Data.SetPanelHidden(hidden)
    ns.BagHook.Update()
end

function Checklist.OnBagsClosed()
    ns.Menu.Hide()
    Checklist.tab:Hide()
    if not standalone then
        Checklist.frame:Hide()
        dockedTo, panelAnchor = nil, nil
    end
end

function Checklist.ShowStandalone()
    local f = Checklist.frame
    standalone = true
    dockedTo, panelAnchor = nil, nil
    Checklist.tab:Hide()
    local pos = ns.Data.GetPanel().pos
    if pos then
        ApplySavedPos(pos)
    else
        f:ClearAllPoints()
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
    Checklist.Refresh()
    f:Show()
end

function Checklist.HideStandalone()
    standalone = false
    Checklist.frame:Hide()
    dockedTo, panelAnchor = nil, nil
    ns.BagHook.Update()   -- re-dock if bags are still open
end

-- /bc toggle: see BagHook.ToggleAction.
function Checklist.Toggle()
    local bagsOpen = ns.BagHook.FindOpenBag(true) ~= nil
    local action = ns.BagHook.ToggleAction(standalone, bagsOpen, ns.Data.GetPanel().hidden)
    if action == "unfloat" then
        Checklist.HideStandalone()
    elseif action == "hide" then
        Checklist.SetHidden(true)
    elseif action == "show" then
        Checklist.SetHidden(false)
    else
        Checklist.ShowStandalone()
    end
end

-- /bc show and /bc hide: see BagHook.ShowHidePlan.
local function ShowOrHide(show)
    local bagsOpen = ns.BagHook.FindOpenBag(true) ~= nil
    local plan = ns.BagHook.ShowHidePlan(show, standalone, bagsOpen)
    ns.Data.SetPanelHidden(plan.hidden)
    if plan.float == "open" then
        Checklist.ShowStandalone()
    elseif plan.float == "close" then
        Checklist.HideStandalone()   -- re-checks the bags too
    else
        ns.BagHook.Update()
    end
end

function Checklist.Show()
    ShowOrHide(true)
end

function Checklist.Hide()
    ShowOrHide(false)
end
