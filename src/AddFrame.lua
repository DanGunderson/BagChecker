-- The "Add item" window. Top half: a search box and a scrolling result list
-- (icon + name); typing searches bags and the item database, a shift-clicked
-- link or an item ID shows that one item, and clicking a result selects it.
-- Bottom half: minimum, list checkboxes, new list / presets, and Save.
-- Selecting an item that's already tracked switches to editing it.
local _, ns = ...

local AddFrame = {}
ns.AddFrame = AddFrame

local WIDTH = 300
local HEIGHT = 572
local PADDING = 12
local INNER_WIDTH = WIDTH - PADDING * 2
local LIST_TOP = 90             -- title + search box + hint (up to two lines)
local RESULTS_HEIGHT = 180
local ROW_HEIGHT = 20
local ICON_SIZE = 16
local SCROLL_STEP = ROW_HEIGHT * 3
local RESULT_LIMIT = 50
local LISTS_HEIGHT = 104
local CHECK_HEIGHT = 22
local PRESET_ROW = 16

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
local editing = false       -- the selected item is already tracked
local locked = false        -- opened by the checklist's Edit: one item only
local checked = {}          -- list name -> true, for the item being added/edited
local rowPool, checkPool, presetPool = {}, {}, {}

local Refresh, RefreshLists

local function MakeScroll(parent, width, height)
    local scroll = CreateFrame("ScrollFrame", nil, parent)
    scroll:SetSize(width, height)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local offset = self:GetVerticalScroll() - delta * SCROLL_STEP
        offset = math.max(0, math.min(offset, self:GetVerticalScrollRange()))
        self:SetVerticalScroll(offset)
    end)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(width, 1)
    scroll:SetScrollChild(content)
    return scroll, content
end

---------------------------------------------------------------------------
-- Selection, minimum, Save state

local function UpdateSaveButton()
    local ok = selectedID ~= nil and ns.Data.ParseMin(frame.minBox:GetText()) ~= nil
    frame.save:SetEnabled(ok)
    frame.save:SetText(editing and "Save changes" or "Save")
    frame.minError:SetShown(ns.Data.ParseMin(frame.minBox:GetText()) == nil)
end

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
        frame.selectedText:SetText(editing and (name .. "  |cff999999(tracked: editing)|r") or name)
        frame.selectedText:SetFontObject("GameFontHighlight")
    else
        frame.selectedIcon:Hide()
        frame.selectedText:SetText("Nothing selected")
        frame.selectedText:SetFontObject("GameFontDisable")
    end
    UpdateSaveButton()
end

local function ResetFields()
    frame.minBox:SetText("1")
    wipe(checked)
end

local function Select(id)
    local wasEditing = editing
    selectedID = id
    local item = id and ns.Data.GetItem(id)
    editing = item ~= nil
    if item then
        frame.minBox:SetText(tostring(item.min))
        wipe(checked)
        for name in pairs(item.lists) do
            checked[name] = true
        end
    elseif wasEditing then
        -- Don't carry another item's settings over to a new one.
        ResetFields()
    end
    RefreshLists()
    UpdateSelection()
end

---------------------------------------------------------------------------
-- Search results

local function Row_OnClick(self)
    Select(self.itemID)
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
        row:SetSize(INNER_WIDTH, ROW_HEIGHT)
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

local function ResultTag(item)
    if ns.Data.IsTracked(item.id) then
        return "tracked"
    end
    return item.inBags and "in bags" or ""
end

Refresh = function()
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
        row.tag:SetText(ResultTag(item))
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

---------------------------------------------------------------------------
-- Lists

-- Left-click ticks; right-click opens Rename / Delete for the list (the
-- button has already toggled itself, so put it back first).
local function Check_OnClick(self, button)
    if button == "RightButton" then
        self:SetChecked(checked[self.listName] == true)
        ns.ListMenu.Open(self, self.listName)
        return
    end
    checked[self.listName] = self:GetChecked() and true or nil
end

local function GetCheck(i)
    local check = checkPool[i]
    if not check then
        check = CreateFrame("CheckButton", nil, frame.listContent, "UICheckButtonTemplate")
        check:SetSize(CHECK_HEIGHT, CHECK_HEIGHT)
        check:SetPoint("TOPLEFT", 0, -(i - 1) * CHECK_HEIGHT)
        check.label = check:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        check.label:SetPoint("LEFT", check, "RIGHT", 2, 0)
        -- Stretch the clickable area over the name so it can be right-clicked.
        check:SetHitRectInsets(0, -(INNER_WIDTH - CHECK_HEIGHT - 24), 0, 0)
        check:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        check:SetScript("OnClick", Check_OnClick)
        checkPool[i] = check
    end
    return check
end

RefreshLists = function()
    local lists = ns.Data.GetLists()
    for i, name in ipairs(lists) do
        local check = GetCheck(i)
        check.listName = name
        check.label:SetText(name)
        check:SetChecked(checked[name] == true)
        check:Show()
    end
    for i = #lists + 1, #checkPool do
        checkPool[i]:Hide()
    end
    frame.listContent:SetHeight(math.max(1, #lists * CHECK_HEIGHT))
    frame.noLists:SetShown(#lists == 0)
end

local function AddListAndCheck(name)
    local canonical, reason = ns.Data.AddList(name)
    if not canonical then
        if reason == "reserved" then
            ns.Print("General is built in: items with no list go there.")
        end
        return false
    end
    checked[canonical] = true
    RefreshLists()
    return true
end

local function OnNewList()
    if AddListAndCheck(frame.newList:GetText()) then
        frame.newList:SetText("")
    end
    frame.newList:ClearFocus()
end

-- A simple popup instead of a dropdown template, which varies by client.
local function GetPresetButton(i)
    local button = presetPool[i]
    if not button then
        button = CreateFrame("Button", nil, frame.presetMenu)
        button:SetSize(160, PRESET_ROW)
        button.text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        button.text:SetPoint("LEFT", 6, 0)
        button:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        button:SetScript("OnClick", function(self)
            frame.presetMenu:Hide()
            if self.preset then
                AddListAndCheck(self.preset)
            end
        end)
        presetPool[i] = button
    end
    return button
end

local function ShowPresetMenu()
    local menu = frame.presetMenu
    if menu:IsShown() then
        menu:Hide()
        return
    end
    local unused = ns.Data.GetUnusedPresets()
    local entries = {}
    local function addGroup(title, names)
        if #names > 0 then
            entries[#entries + 1] = { header = title }
            for _, name in ipairs(names) do
                entries[#entries + 1] = { preset = name }
            end
        end
    end
    addGroup("Raids", unused.raids)
    addGroup("Professions", unused.professions)
    if #entries == 0 then
        entries[1] = { header = "All presets added" }
    end

    for i, entry in ipairs(entries) do
        local button = GetPresetButton(i)
        button:SetPoint("TOPLEFT", 6, -6 - (i - 1) * PRESET_ROW)
        button.preset = entry.preset
        button.text:SetText(entry.preset or entry.header)
        button.text:SetFontObject(entry.preset and "GameFontHighlightSmall" or "GameFontNormalSmall")
        button:SetEnabled(entry.preset ~= nil)
        button:Show()
    end
    for i = #entries + 1, #presetPool do
        presetPool[i]:Hide()
    end
    menu:SetHeight(12 + #entries * PRESET_ROW)
    menu:Show()
end

---------------------------------------------------------------------------
-- Save

local function OnSave()
    local min = ns.Data.ParseMin(frame.minBox:GetText())
    if not selectedID or not min then
        return
    end
    local ok, err
    if editing then
        ok, err = ns.Data.UpdateItem(selectedID, min, checked)
    else
        ok, err = ns.Data.AddItem(selectedID, min, checked)
    end
    if not ok then
        ns.Print("Couldn't save that item (" .. tostring(err) .. ").")
        return
    end

    local lists = {}
    for name in pairs(checked) do
        lists[#lists + 1] = name
    end
    table.sort(lists)
    local where = #lists > 0 and table.concat(lists, ", ") or ns.Data.GENERAL
    local name = ns.ItemCache.NameOf(selectedID) or ("item #" .. selectedID)
    local verb = editing and "Updated" or "Added"
    ns.Print(("%s %s (min %d) in %s."):format(verb, name, min, where))

    if ns.Checklist.frame and ns.Checklist.frame:IsShown() then
        ns.Checklist.Refresh()
    end
    if locked then
        frame:Hide()
        return
    end
    -- Stay open for the next item: clear the selection and minimum, keep
    -- the search and the ticked lists, and put the cursor back in search
    -- with its text selected so typing starts a new search.
    selectedID, editing = nil, false
    frame.minBox:SetText("1")
    frame.hint:SetText(("%s %s. Pick another item, or close the window."):format(verb, name))
    Refresh()
    frame.search:SetFocus()
    frame.search:HighlightText()
end

---------------------------------------------------------------------------
-- Shift-click links

-- Shift-clicking an item calls the chat link inserter; when our search box
-- has focus, put the link there too.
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

---------------------------------------------------------------------------
-- Layout

local function Label(parent, text, font)
    local label = parent:CreateFontString(nil, "OVERLAY", font or "GameFontNormalSmall")
    label:SetText(text)
    return label
end

local function Create()
    local f = CreateFrame("Frame", "BagCheckerAddFrame", UIParent, "BackdropTemplate")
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
    table.insert(UISpecialFrames, "BagCheckerAddFrame")
    frame = f

    f.title = Label(f, "Add item", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", PADDING, -PADDING)

    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", -2, -2)

    -- Search
    f.search = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    f.search:SetSize(INNER_WIDTH - 6, 20)
    f.search:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 6, -8)
    f.search:SetAutoFocus(false)
    f.search:SetScript("OnTextChanged", function() Refresh() end)
    f.search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    f.search:SetScript("OnEnterPressed", function(self)
        if results[1] then
            Select(results[1].id)
        end
        self:ClearFocus()
    end)

    f.hint = Label(f, "Type a name, shift-click an item, or enter an item ID.", "GameFontDisableSmall")
    f.hint:SetPoint("TOPLEFT", f.search, "BOTTOMLEFT", -6, -4)
    -- Long hints ("Added <name>. Pick another item…") wrap inside the window.
    f.hint:SetWidth(INNER_WIDTH)
    f.hint:SetJustifyH("LEFT")
    f.hint:SetWordWrap(true)
    f.hint:SetMaxLines(2)

    f.scroll, f.content = MakeScroll(f, INNER_WIDTH, RESULTS_HEIGHT)
    f.scroll:SetPoint("TOPLEFT", PADDING, -LIST_TOP)

    f.emptyHint = Label(f, "", "GameFontDisableSmall")
    f.emptyHint:SetPoint("TOP", f.scroll, "TOP", 0, -12)

    f.divider = f:CreateTexture(nil, "ARTWORK")
    f.divider:SetColorTexture(1, 1, 1, 0.15)
    f.divider:SetSize(INNER_WIDTH, 1)
    f.divider:SetPoint("TOPLEFT", f.scroll, "BOTTOMLEFT", 0, -6)

    -- Selected item
    f.selectedIcon = f:CreateTexture(nil, "ARTWORK")
    f.selectedIcon:SetSize(20, 20)
    f.selectedIcon:SetPoint("TOPLEFT", f.divider, "BOTTOMLEFT", 2, -8)
    f.selectedText = Label(f, "", "GameFontDisable")
    f.selectedText:SetPoint("LEFT", f.selectedIcon, "RIGHT", 8, 0)
    f.selectedText:SetPoint("RIGHT", f, "RIGHT", -PADDING, 0)
    f.selectedText:SetJustifyH("LEFT")
    f.selectedText:SetWordWrap(false)

    -- Minimum
    f.minLabel = Label(f, "Minimum to carry:")
    f.minLabel:SetPoint("TOPLEFT", f.divider, "BOTTOMLEFT", 0, -42)
    f.minBox = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    f.minBox:SetSize(50, 20)
    f.minBox:SetPoint("LEFT", f.minLabel, "RIGHT", 12, 0)
    f.minBox:SetAutoFocus(false)
    f.minBox:SetMaxLetters(5)
    f.minBox:SetScript("OnTextChanged", function() UpdateSaveButton() end)
    f.minBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    f.minBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    f.minError = Label(f, "whole number, 1 or more", "GameFontRedSmall")
    f.minError:SetPoint("LEFT", f.minBox, "RIGHT", 8, 0)

    -- Lists
    f.listsLabel = Label(f, "Lists |cff999999(none ticked: General)|r")
    f.listsLabel:SetPoint("TOPLEFT", f.minLabel, "BOTTOMLEFT", 0, -16)
    f.listScroll, f.listContent = MakeScroll(f, INNER_WIDTH, LISTS_HEIGHT)
    f.listScroll:SetPoint("TOPLEFT", f.listsLabel, "BOTTOMLEFT", 0, -4)
    f.noLists = Label(f, "No lists yet. Add one below, or leave it in General.", "GameFontDisableSmall")
    f.noLists:SetPoint("TOPLEFT", f.listScroll, "TOPLEFT", 4, -6)

    f.newList = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    f.newList:SetSize(130, 20)
    f.newList:SetPoint("TOPLEFT", f.listScroll, "BOTTOMLEFT", 6, -6)
    f.newList:SetAutoFocus(false)
    f.newList:SetMaxLetters(40)
    f.newList:SetScript("OnEnterPressed", OnNewList)
    f.newList:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    f.addList = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.addList:SetSize(64, 22)
    f.addList:SetPoint("LEFT", f.newList, "RIGHT", 6, 0)
    f.addList:SetText("New list")
    f.addList:SetScript("OnClick", OnNewList)

    f.presets = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.presets:SetSize(70, 22)
    f.presets:SetPoint("LEFT", f.addList, "RIGHT", 4, 0)
    f.presets:SetText("Presets")
    f.presets:SetScript("OnClick", ShowPresetMenu)

    f.presetMenu = CreateFrame("Frame", nil, f, "BackdropTemplate")
    f.presetMenu:SetWidth(172)
    f.presetMenu:SetBackdrop(BACKDROP)
    f.presetMenu:SetBackdropColor(0, 0, 0, 0.95)
    f.presetMenu:SetFrameStrata("FULLSCREEN_DIALOG")
    f.presetMenu:SetPoint("TOPLEFT", f.presets, "BOTTOMLEFT", 0, -2)
    f.presetMenu:SetClampedToScreen(true)
    f.presetMenu:EnableMouse(true)
    f.presetMenu:Hide()

    -- Save / Cancel
    f.save = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.save:SetSize(110, 24)
    f.save:SetPoint("BOTTOMLEFT", PADDING, PADDING)
    f.save:SetScript("OnClick", OnSave)

    f.cancel = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.cancel:SetSize(80, 24)
    f.cancel:SetPoint("BOTTOMRIGHT", -PADDING, PADDING)
    f.cancel:SetText("Cancel")
    f.cancel:SetScript("OnClick", function() f:Hide() end)

    f:SetScript("OnHide", function()
        f.search:ClearFocus()
        f.minBox:ClearFocus()
        f.newList:ClearFocus()
        f.presetMenu:Hide()
        ns.Menu.Hide()
        GameTooltip:Hide()
    end)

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

-- Opens the window, empty; or with itemID given, with that item selected
-- (in edit mode if it's tracked). lockToItem (the checklist's right-click
-- Edit) turns search off so only that item's minimum and lists can change,
-- and Save then closes the window; otherwise it stays open for more items.
function AddFrame.Open(itemID, lockToItem)
    if not frame then
        Create()
    end
    locked = (lockToItem and itemID ~= nil) and true or false
    editing = false
    ResetFields()
    frame:Show()
    RescanBags()
    frame.title:SetText(locked and "Edit item" or "Add item")
    frame.search:SetText(locked and tostring(itemID) or "")
    frame.search:SetEnabled(not locked)
    frame.hint:SetText(locked and "Change the minimum or lists, then save."
        or "Type a name, shift-click an item, or enter an item ID.")
    frame.scroll:SetVerticalScroll(0)
    frame.listScroll:SetVerticalScroll(0)
    Select(itemID)
    Refresh()
    if not itemID then
        frame.search:SetFocus()
    end
end

-- A list was renamed (old -> new) or deleted (new is nil) from a menu, or
-- the lists were reordered (both nil): keep the ticks in step, and leave
-- edit mode if the item stopped being tracked.
function AddFrame.OnListChanged(old, new)
    if not frame then
        return
    end
    if old and checked[old] then
        checked[old] = nil
        if new then
            checked[new] = true
        end
    end
    if editing and not ns.Data.GetItem(selectedID) then
        editing = false
    end
    if frame:IsShown() then
        RefreshLists()
        Refresh()   -- result tags ("tracked") and the selection line
    end
end

function AddFrame.GetSelected()
    return selectedID
end
