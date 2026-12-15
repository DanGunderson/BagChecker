-- Right-click Rename / Move / Sort / Delete for a list, from a checklist
-- section header or a list name in the Add window. General (the items with no list) can
-- only be deleted, which stops tracking its items.
local _, ns = ...

local ListMenu = {}
ns.ListMenu = ListMenu

-- Called after a list is renamed (old, new) or deleted (old, nil), or with
-- no names when only the order changed.
local function Changed(old, new)
    if ns.Checklist.frame and ns.Checklist.frame:IsShown() then
        ns.Checklist.Refresh()
    end
    if ns.AddFrame.OnListChanged then
        ns.AddFrame.OnListChanged(old, new)
    end
end

local RENAME_ERRORS = {
    missing = "That list no longer exists.",
    empty = "A list needs a name.",
    invalid = "A list needs a name.",
    reserved = "General is built in, so it can't be a list name.",
}

-- Returns true if renamed; otherwise prints why and returns false.
function ListMenu.Rename(old, new)
    local renamed, reason = ns.Data.RenameList(old, new)
    if not renamed then
        if reason == "exists" then
            ns.Print(("There's already a list called %s."):format(tostring(new):match("^%s*(.-)%s*$")))
        else
            ns.Print(RENAME_ERRORS[reason] or ("Couldn't rename that list (" .. tostring(reason) .. ")."))
        end
        return false
    end
    if renamed ~= old then
        ns.Print(("Renamed %s to %s."):format(old, renamed))
        Changed(old, renamed)
    end
    return true
end

local MAX_NAMES = 10   -- names listed in the Delete popup before "and N more"

local NAME_WAIT = 1     -- s: longest wait for item names before showing it

-- How the Delete prompt should look: "plain" when no item would be left
-- without a list, else "items" plus text saying how many and naming them
-- (sorted, one per line). The third value counts names not loaded yet
-- (shown as "item #ID"); asking for them starts loading them.
function ListMenu.DeletePrompt(name)
    local ids = ns.Data.ItemsOnlyIn(name)
    local count = #ids
    if count == 0 then
        return "plain"
    end
    local names, loading = {}, 0
    for i, id in ipairs(ids) do
        names[i] = ns.ItemCache.NameOf(id)
        if not names[i] then
            loading = loading + 1
            names[i] = "item #" .. id
        end
    end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)

    local shown = {}
    for i = 1, math.min(count, MAX_NAMES) do
        shown[#shown + 1] = names[i]   -- no bullets: popup text is centred
    end
    if count > MAX_NAMES then
        shown[#shown + 1] = ("...and %d more"):format(count - MAX_NAMES)
    end
    local heading = count == 1 and "1 item is only in this list:"
        or ("%d items are only in this list:"):format(count)
    return "items", heading .. "\n\n" .. table.concat(shown, "\n"), loading
end

local function IsGeneral(name)
    return name:lower() == ns.Data.GENERAL:lower()
end

local function DeleteGeneral()
    local count = ns.Data.ClearGeneral()
    if count == 0 then
        ns.Print(("%s has no items."):format(ns.Data.GENERAL))
        return false
    end
    ns.Print(("Deleted the list %s and stopped tracking %s."):format(ns.Data.GENERAL,
        count == 1 and "1 item" or (count .. " items")))
    Changed(ns.Data.GENERAL, nil)
    return true
end

function ListMenu.Delete(name, removeItems)
    if IsGeneral(name) then
        return DeleteGeneral()
    end
    local count = #ns.Data.ItemsOnlyIn(name)
    if not ns.Data.DeleteList(name, removeItems) then
        ns.Print("That list no longer exists.")
        return false
    end
    local what = count == 1 and "1 item" or (count .. " items")
    if count == 0 then
        ns.Print(("Deleted the list %s."):format(name))
    elseif removeItems then
        ns.Print(("Deleted the list %s and stopped tracking %s."):format(name, what))
    else
        ns.Print(("Deleted the list %s; moved %s to General."):format(name, what))
    end
    Changed(name, nil)
    return true
end

---------------------------------------------------------------------------
-- Popups

local function EditBoxOf(popup)
    return (popup.GetEditBox and popup:GetEditBox()) or popup.editBox or popup.EditBox
end

StaticPopupDialogs["BAGCHECKER_RENAME_LIST"] = {
    text = "Rename the list %s:",
    button1 = "Rename",
    button2 = "Cancel",
    hasEditBox = true,
    maxLetters = 40,
    OnShow = function(self, data)
        local box = EditBoxOf(self)
        box:SetText(data or self.data or "")
        box:HighlightText()
        box:SetFocus()
    end,
    -- Returning true keeps the popup open so a refused name can be fixed.
    OnAccept = function(self, data)
        return not ListMenu.Rename(data or self.data, EditBoxOf(self):GetText())
    end,
    EditBoxOnEnterPressed = function(box, data)
        local popup = box:GetParent()
        if ListMenu.Rename(data or popup.data, box:GetText()) then
            popup:Hide()
        end
    end,
    EditBoxOnEscapePressed = function(box)
        box:GetParent():Hide()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["BAGCHECKER_DELETE_LIST"] = {
    text = 'Are you sure you want to delete the "%s" list?',
    button1 = "Delete",
    button2 = "Cancel",
    OnAccept = function(self, data)
        ListMenu.Delete(data or self.data, false)
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

local function RemoveItems(self, data)
    ListMenu.Delete(data or self.data, true)
end

StaticPopupDialogs["BAGCHECKER_DELETE_LIST_ITEMS"] = {
    text = 'Are you sure you want to delete the "%s" list?\n\n%s\n\n'
        .. "Move these items to another list or delete them altogether?",
    button1 = "Move items to General",
    button2 = "Cancel",
    button3 = "Remove items and list",
    OnAccept = function(self, data)
        ListMenu.Delete(data or self.data, false)
    end,
    OnAlt = RemoveItems,       -- button3, older popup code
    OnButton3 = RemoveItems,   -- button3, newer popup code
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

-- General has nowhere to move its items, so its only choice is removing them.
StaticPopupDialogs["BAGCHECKER_DELETE_GENERAL"] = {
    text = 'Are you sure you want to delete the "%s" list?\n\n%s\n\n'
        .. "These items will no longer be tracked.",
    button1 = "Remove items and list",
    button2 = "Cancel",
    OnAccept = function(self, data)
        ListMenu.Delete(data or self.data, true)
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

local function ShowDelete(name)
    local kind, detail = ListMenu.DeletePrompt(name)
    if IsGeneral(name) then
        if kind == "items" then
            StaticPopup_Show("BAGCHECKER_DELETE_GENERAL", name, detail, name)
        end
    elseif kind == "plain" then
        StaticPopup_Show("BAGCHECKER_DELETE_LIST", name, nil, name)
    else
        StaticPopup_Show("BAGCHECKER_DELETE_LIST_ITEMS", name, detail, name)
    end
end

-- The popup's text is fixed once shown, so when item names are still
-- loading from the server, wait for them (at most NAME_WAIT) first.
local waitingFor            -- list name whose Delete popup is waiting
local listening = false

local function ShowWaiting()
    local name = waitingFor
    waitingFor = nil
    if name then
        ShowDelete(name)
    end
end

local function AskDelete(name)
    local _, _, loading = ListMenu.DeletePrompt(name)
    if not loading or loading == 0 then
        ShowDelete(name)
        return
    end
    if not listening then
        listening = true
        ns.ItemCache.OnLoaded(function()
            if waitingFor then
                local _, _, still = ListMenu.DeletePrompt(waitingFor)
                if still == 0 then
                    ShowWaiting()
                end
            end
        end)
    end
    waitingFor = name
    C_Timer.After(NAME_WAIT, function()
        if waitingFor == name then
            ShowWaiting()
        end
    end)
end

-- Opens the menu for a list, below anchor. General can't be renamed or
-- moved (it's always last). fromChecklist: moves pass over lists with no
-- items, since the checklist doesn't show them.
function ListMenu.Open(anchor, name, fromChecklist)
    if not name then
        return
    end
    if IsGeneral(name) then
        ns.Menu.Show(anchor, ns.Data.GENERAL, {
            { text = "Delete", onClick = function() AskDelete(ns.Data.GENERAL) end },
        })
        return
    end
    local entries = {
        { text = "Rename", onClick = function()
            StaticPopup_Show("BAGCHECKER_RENAME_LIST", name, nil, name)
        end },
    }
    local function AddMove(text, dir)
        if ns.Data.CanMoveList(name, dir, fromChecklist) then
            entries[#entries + 1] = { text = text, onClick = function()
                if ns.Data.MoveList(name, dir, fromChecklist) then
                    Changed()
                end
            end }
        end
    end
    AddMove("Move up", -1)
    AddMove("Move down", 1)
    if #ns.Data.GetLists() > 1 then
        entries[#entries + 1] = { text = "Sort A-Z", onClick = function()
            ns.Data.SortLists()
            Changed()
        end }
    end
    entries[#entries + 1] = { text = "Delete", onClick = function() AskDelete(name) end }
    ns.Menu.Show(anchor, name, entries)
end
