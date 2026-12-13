-- Power-user slash commands: /bc add, /bc remove. Parsing is pure.
local _, ns = ...

local Commands = {}
ns.Commands = Commands

local function Trim(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- "<itemID or item link> [min] [list name]" -> id, min, listName (or nil).
function Commands.ParseAdd(text)
    if type(text) ~= "string" then
        return nil
    end
    text = Trim(text)
    local id, rest
    -- Item links look like <colour>|Hitem:ID:...|h[Name]|h|r. The colour part
    -- varies (|cffRRGGBB, or |cnIQ4: on modern clients), so key off |Hitem:.
    local _, idEnd, linkID = text:find("|Hitem:(%d+)")
    if linkID then
        local _, nameEnd = text:find("|h%[.-%]|h", idEnd + 1)
        if not nameEnd then
            return nil
        end
        id, rest = tonumber(linkID), (text:sub(nameEnd + 1):gsub("^|r", ""))
    else
        local digits, remainder = text:match("^(%d+)(.*)$")
        if not digits then
            return nil
        end
        id, rest = tonumber(digits), remainder
    end
    rest = Trim(rest)
    local min = 1
    local minText, afterMin = rest:match("^(%d+)%s*(.*)$")
    if minText then
        min, rest = tonumber(minText), afterMin
    end
    local list = Trim(rest)
    if list == "" then
        list = nil
    end
    return id, min, list
end

ns.commands.add = function(text)
    local id, min, list = Commands.ParseAdd(text)
    if not id then
        ns.Print("usage: /bc add <itemID or shift-click item> [min] [list name]")
        if text and text ~= "" then
            -- "||" displays a literal "|", so the raw link codes are visible.
            ns.Print("could not read: " .. text:gsub("|", "||"))
        end
        return
    end
    local lists = list and { [list] = true } or {}
    local ok, err = ns.Data.AddItem(id, min, lists)
    if not ok and err == "exists" then
        ok = ns.Data.UpdateItem(id, min, lists)
    end
    if not ok then
        ns.Print("could not add item " .. tostring(id) .. " (" .. tostring(err) .. ")")
        return
    end
    ns.Print(("tracking item %d: min %d, list %s"):format(id, min, list or "General"))
    ns.Checklist.Refresh()
end

ns.commands.remove = function(text)
    local id = tonumber((text or ""):match("(%d+)"))
    if id and ns.Data.RemoveItem(id) then
        ns.Print("stopped tracking item " .. id)
        ns.Checklist.Refresh()
    else
        ns.Print("usage: /bc remove <itemID> (item must be tracked)")
    end
end
