-- Right-click Rename / Delete for a list, from a checklist section header
-- or a list name in the Add window. General has no menu.
local _, ns = ...

local ListMenu = {}
ns.ListMenu = ListMenu

-- Called after a list is renamed (old, new) or deleted (old, nil).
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

-- How the Delete prompt should look: "plain" when no item would be left
-- without a list, else "items" plus a sentence saying how many.
function ListMenu.DeletePrompt(name)
    local count = #ns.Data.ItemsOnlyIn(name)
    if count == 0 then
        return "plain"
    end
    if count == 1 then
        return "items", "1 item is only in this list."
    end
    return "items", ("%d items are only in this list."):format(count)
end

function ListMenu.Delete(name, removeItems)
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

StaticPopupDialogs["BAGCHECK_RENAME_LIST"] = {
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

StaticPopupDialogs["BAGCHECK_DELETE_LIST"] = {
    text = "Delete the list %s?",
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

StaticPopupDialogs["BAGCHECK_DELETE_LIST_ITEMS"] = {
    text = "Delete the list %s?\n\n%s",
    button1 = "Move to General",
    button2 = "Cancel",
    button3 = "Remove items",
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

local function AskDelete(name)
    local kind, detail = ListMenu.DeletePrompt(name)
    if kind == "plain" then
        StaticPopup_Show("BAGCHECK_DELETE_LIST", name, nil, name)
    else
        StaticPopup_Show("BAGCHECK_DELETE_LIST_ITEMS", name, detail, name)
    end
end

-- Opens the menu for a list, below anchor. Does nothing for General.
function ListMenu.Open(anchor, name)
    if not name or name:lower() == ns.Data.GENERAL:lower() then
        return
    end
    ns.Menu.Show(anchor, name, {
        { text = "Rename", onClick = function()
            StaticPopup_Show("BAGCHECK_RENAME_LIST", name, nil, name)
        end },
        { text = "Delete", onClick = function() AskDelete(name) end },
    })
end
