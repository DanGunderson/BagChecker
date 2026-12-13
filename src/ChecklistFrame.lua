-- The checklist panel. Docks beside the open bags, or floats when toggled
-- with /bc (fallback for setups without Blizzard bags).
local _, ns = ...

local Checklist = {}
ns.Checklist = Checklist

local WIDTH = 240
local MIN_HEIGHT = 110
local MAX_HEIGHT = 480
local PADDING = 10
local GAP = 2           -- px between panel and bag frame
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
local dockedTo, dockedFlipped

local function OnAddClicked()
    if ns.AddFrame and ns.AddFrame.Open then
        ns.AddFrame.Open()
    else
        ns.Print("The Add window is coming in a later build.")
    end
end

function Checklist.Create()
    local f = CreateFrame("Frame", "BagCheckPanel", UIParent, "BackdropTemplate")
    f:SetSize(WIDTH, MIN_HEIGHT)
    f:SetBackdrop(BACKDROP)
    f:SetBackdropColor(0, 0, 0, 0.85)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:Hide()

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", PADDING, -PADDING)
    f.title:SetText("BagCheck")

    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", -2, -2)
    f.close:SetScript("OnClick", function() Checklist.HideStandalone() end)
    f.close:Hide()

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

    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)

    Checklist.frame = f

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

-- Row widgets are pooled and reused across refreshes.
local headerPool, itemPool = {}, {}

local function GetHeader(i)
    local header = headerPool[i]
    if not header then
        header = Checklist.frame.content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        header:SetJustifyH("LEFT")
        header:SetWidth(LIST_WIDTH)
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
-- Right-click menu: Edit / Remove. A small frame of our own rather than a
-- dropdown template, which differs between clients.

local MENU_ROW = 18
local rowMenu

local function ItemName(id)
    return ns.ItemCache.NameOf(id) or ("item #" .. id)
end

StaticPopupDialogs["BAGCHECK_REMOVE_ITEM"] = {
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

local function MenuButton(menu, index, text, onClick)
    local button = CreateFrame("Button", nil, menu)
    button:SetSize(110, MENU_ROW)
    button:SetPoint("TOPLEFT", 6, -6 - (index - 1) * MENU_ROW)
    button.text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.text:SetPoint("LEFT", 6, 0)
    button.text:SetText(text)
    button:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    button:SetScript("OnClick", function()
        menu:Hide()
        onClick(menu.itemID)
    end)
    return button
end

local function CreateRowMenu()
    local menu = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    menu:SetSize(122, 12 + MENU_ROW * 3)
    menu:SetBackdrop(BACKDROP)
    menu:SetBackdropColor(0, 0, 0, 0.95)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    menu:Hide()

    menu.title = menu:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    menu.title:SetPoint("TOPLEFT", 12, -8)
    menu.title:SetPoint("RIGHT", -8, 0)
    menu.title:SetJustifyH("LEFT")
    menu.title:SetWordWrap(false)

    MenuButton(menu, 2, "Edit", function(id)
        ns.AddFrame.Open(id, true)
    end)
    MenuButton(menu, 3, "Remove", function(id)
        StaticPopup_Show("BAGCHECK_REMOVE_ITEM", ItemName(id), nil, id)
    end)

    -- Close when clicking anywhere else, where the client has the event.
    local valid = C_EventUtils and C_EventUtils.IsEventValid
    if valid and valid("GLOBAL_MOUSE_DOWN") then
        menu:RegisterEvent("GLOBAL_MOUSE_DOWN")
        menu:SetScript("OnEvent", function(self)
            if self:IsShown() and not self:IsMouseOver() then
                self:Hide()
            end
        end)
    end
    return menu
end

local function ItemRow_OnClick(self, button)
    if button ~= "RightButton" then
        return
    end
    rowMenu = rowMenu or CreateRowMenu()
    GameTooltip:Hide()
    rowMenu.itemID = self.itemID
    rowMenu.title:SetText(ItemName(self.itemID))
    rowMenu:ClearAllPoints()
    rowMenu:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 16, 2)
    rowMenu:Show()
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
            header:SetText(row.text)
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

local function SetStandaloneChrome(on)
    local f = Checklist.frame
    f.close:SetShown(on)
    if on then
        f:RegisterForDrag("LeftButton")
    else
        f:RegisterForDrag()
    end
end

function Checklist.DockTo(target)
    -- A panel the user floated with /bc stays put until they close it.
    if standalone then
        return
    end
    local f = Checklist.frame
    local flip = ns.BagHook.ShouldFlip(target:GetLeft() or 0, WIDTH + GAP)
    if target ~= dockedTo or flip ~= dockedFlipped then
        f:ClearAllPoints()
        if flip then
            f:SetPoint("TOPLEFT", target, "TOPRIGHT", GAP, 0)
        else
            f:SetPoint("TOPRIGHT", target, "TOPLEFT", -GAP, 0)
        end
        dockedTo, dockedFlipped = target, flip
    end
    if not f:IsShown() then
        Checklist.Refresh()
        f:Show()
    end
end

function Checklist.OnBagsClosed()
    if rowMenu then
        rowMenu:Hide()
    end
    if not standalone then
        Checklist.frame:Hide()
        dockedTo = nil
    end
end

function Checklist.ShowStandalone()
    local f = Checklist.frame
    standalone = true
    dockedTo = nil
    SetStandaloneChrome(true)
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    Checklist.Refresh()
    f:Show()
end

function Checklist.HideStandalone()
    standalone = false
    SetStandaloneChrome(false)
    Checklist.frame:Hide()
    dockedTo = nil
    ns.BagHook.Update()   -- re-dock if bags are still open
end

function Checklist.Toggle()
    if standalone then
        Checklist.HideStandalone()
    else
        Checklist.ShowStandalone()
    end
end
