-- The "Add item" window: a search box and a scrolling result list (icon +
-- name). Typing searches bags and the item database; a shift-clicked link or
-- an item ID shows that one item. Clicking a result selects it. The minimum,
-- lists and Save button come in Task 7, below the results.
local _, ns = ...

local AddFrame = {}
ns.AddFrame = AddFrame

local WIDTH = 300
local HEIGHT = 420
local PADDING = 12
local LIST_TOP = 78         -- title + search box + hint
local LIST_BOTTOM = 44      -- room for the selection line (and Task 7's fields)
local LIST_WIDTH = WIDTH - PADDING * 2
local ROW_HEIGHT = 20
local ICON_SIZE = 16
local SCROLL_STEP = ROW_HEIGHT * 3
local RESULT_LIMIT = 50

local BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local frame
local bagItems = {}         -- cached on open and on bag changes
local results = {}
local selectedID
local rowPool = {}

local function UpdateSelection()
    for _, row in ipairs(rowPool) do
        if row:IsShown() and row.itemID == selectedID then
            row:LockHighlight()
        else
            row:UnlockHighlight()
        end
    end
    if selectedID then
        local name = ns.ItemCache.NameOf(selectedID) or ("Item #" .. selectedID)
        frame.selectedIcon:SetTexture(ns.ItemCache.IconOf(selectedID))
        frame.selectedIcon:Show()
        frame.selectedText:SetText(name)
        frame.selectedText:SetFontObject("GameFontHighlight")
    else
        frame.selectedIcon:Hide()
        frame.selectedText:SetText("Nothing selected")
        frame.selectedText:SetFontObject("GameFontDisable")
    end
end

local function Row_OnClick(self)
    selectedID = self.itemID
    UpdateSelection()
end

local function Row_OnEnter(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(self.itemID)
    GameTooltip:Show()
end

local function Row_OnLeave()
    GameTooltip:Hide()
end

local function GetRow(i)
    local row = rowPool[i]
    if not row then
        row = CreateFrame("Button", nil, frame.content)
        row:SetSize(LIST_WIDTH, ROW_HEIGHT)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(ICON_SIZE, ICON_SIZE)
        row.icon:SetPoint("LEFT", 4, 0)
        row.tag = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.tag:SetPoint("RIGHT", -4, 0)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
        row.name:SetPoint("RIGHT", row.tag, "LEFT", -6, 0)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        row:SetScript("OnClick", Row_OnClick)
        row:SetScript("OnEnter", Row_OnEnter)
        row:SetScript("OnLeave", Row_OnLeave)
        rowPool[i] = row
    end
    return row
end

local function Refresh()
    if not frame or not frame:IsShown() then
        return
    end
    local text = frame.search:GetText()
    results = ns.Search.Run(text, bagItems, RESULT_LIMIT)

    for i, item in ipairs(results) do
        local row = GetRow(i)
        row.itemID = item.id
        row.icon:SetTexture(ns.ItemCache.IconOf(item.id))
        row.name:SetText(item.name or ns.ItemCache.NameOf(item.id) or "Loading…")
        row.tag:SetText(item.inBags and "in bags" or "")
        row:Show()
    end
    for i = #results + 1, #rowPool do
        rowPool[i]:Hide()
    end
    frame.content:SetHeight(math.max(1, #results * ROW_HEIGHT))

    if #results == 0 then
        frame.emptyHint:SetText(strtrim(text) == "" and "Your bags are empty." or "No matching items.")
        frame.emptyHint:Show()
    else
        frame.emptyHint:Hide()
    end
    UpdateSelection()
end

local function RescanBags()
    bagItems = ns.Search.BagItems()
end

-- Shift-clicking an item calls the chat link inserter; when our search box
-- has focus, put the link there instead of (also) in chat.
local function OnInsertLink(link)
    if frame and frame:IsShown() and frame.search:HasFocus() and type(link) == "string"
        and link:find("|Hitem:", 1, true) then
        frame.search:SetText(link)
        frame.search:SetCursorPosition(#link)
        Refresh()
    end
end

local function HookLinkInsert()
    if _G.ChatFrameUtil and _G.ChatFrameUtil.InsertLink then
        hooksecurefunc(_G.ChatFrameUtil, "InsertLink", OnInsertLink)
    elseif _G.ChatEdit_InsertLink then
        hooksecurefunc("ChatEdit_InsertLink", OnInsertLink)
    end
end

local function Create()
    local f = CreateFrame("Frame", "BagCheckAddFrame", UIParent, "BackdropTemplate")
    f:SetSize(WIDTH, HEIGHT)
    f:SetPoint("CENTER")
    f:SetBackdrop(BACKDROP)
    f:SetBackdropColor(0, 0, 0, 0.9)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    -- Escape closes the window.
    table.insert(UISpecialFrames, "BagCheckAddFrame")

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", PADDING, -PADDING)
    f.title:SetText("Add item")

    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", -2, -2)

    f.search = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    f.search:SetSize(LIST_WIDTH - 6, 20)
    f.search:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 6, -8)
    f.search:SetAutoFocus(false)
    f.search:SetScript("OnTextChanged", Refresh)
    f.search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    f.search:SetScript("OnEnterPressed", function(self)
        if results[1] then
            selectedID = results[1].id
            UpdateSelection()
        end
        self:ClearFocus()
    end)

    f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.hint:SetPoint("TOPLEFT", f.search, "BOTTOMLEFT", -6, -4)
    f.hint:SetText("Type a name, shift-click an item, or enter an item ID.")

    f.scroll = CreateFrame("ScrollFrame", nil, f)
    f.scroll:SetPoint("TOPLEFT", PADDING, -LIST_TOP)
    f.scroll:SetPoint("BOTTOMRIGHT", -PADDING, LIST_BOTTOM)
    f.scroll:EnableMouseWheel(true)
    f.scroll:SetScript("OnMouseWheel", function(self, delta)
        local offset = self:GetVerticalScroll() - delta * SCROLL_STEP
        offset = math.max(0, math.min(offset, self:GetVerticalScrollRange()))
        self:SetVerticalScroll(offset)
    end)
    f.content = CreateFrame("Frame", nil, f.scroll)
    f.content:SetSize(LIST_WIDTH, 1)
    f.scroll:SetScrollChild(f.content)

    f.emptyHint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.emptyHint:SetPoint("TOP", f.scroll, "TOP", 0, -12)

    f.divider = f:CreateTexture(nil, "ARTWORK")
    f.divider:SetColorTexture(1, 1, 1, 0.15)
    f.divider:SetHeight(1)
    f.divider:SetPoint("BOTTOMLEFT", PADDING, LIST_BOTTOM - 6)
    f.divider:SetPoint("BOTTOMRIGHT", -PADDING, LIST_BOTTOM - 6)

    f.selectedIcon = f:CreateTexture(nil, "ARTWORK")
    f.selectedIcon:SetSize(20, 20)
    f.selectedIcon:SetPoint("BOTTOMLEFT", PADDING + 2, PADDING + 2)
    f.selectedText = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    f.selectedText:SetPoint("LEFT", f.selectedIcon, "RIGHT", 8, 0)
    f.selectedText:SetPoint("RIGHT", -PADDING, 0)
    f.selectedText:SetJustifyH("LEFT")
    f.selectedText:SetWordWrap(false)

    f:SetScript("OnHide", function()
        f.search:ClearFocus()
        GameTooltip:Hide()
    end)

    frame = f

    ns.RegisterEvent("BAG_UPDATE_DELAYED", function()
        if f:IsShown() then
            RescanBags()
            Refresh()
        end
    end)
    ns.ItemCache.OnLoaded(function()
        if f:IsShown() then
            RescanBags()
            Refresh()
        end
    end)
    HookLinkInsert()
end

function AddFrame.Open()
    if not frame then
        Create()
    end
    selectedID = nil
    frame:Show()
    RescanBags()
    frame.search:SetText("")
    frame.scroll:SetVerticalScroll(0)
    Refresh()
    frame.search:SetFocus()
end

-- For Task 7 (Save): the item currently selected, or nil.
function AddFrame.GetSelected()
    return selectedID
end
