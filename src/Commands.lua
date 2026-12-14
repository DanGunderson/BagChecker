-- Power-user slash commands: /bc add, /bc remove. Parsing is pure.
local _, ns = ...

local Commands = {}
ns.Commands = Commands

local function Trim(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function Words(text)
    local words = {}
    for word in text:gmatch("%S+") do
        words[#words + 1] = word
    end
    return words
end

local function Join(words, first, last)
    return table.concat(words, " ", first, last)
end

-- Item name typed as text. The name runs up to the first number (the min);
-- with no number, the longest leading run of words that resolves is the
-- name and the rest is the list. Returns id, rest or nil, "notfound", name.
local function ResolveName(text, resolveName)
    local bracketed, after = text:match("^%[(.-)%]%s*(.*)$")
    if bracketed then
        local id = resolveName(bracketed)
        if not id then
            return nil, "notfound", bracketed
        end
        return id, after
    end

    local words = Words(text)
    for i, word in ipairs(words) do
        if word:match("^%d+$") then
            local name = Join(words, 1, i - 1)
            local id = resolveName(name)
            if not id then
                return nil, "notfound", name
            end
            return id, Join(words, i, #words)
        end
    end
    for i = #words, 1, -1 do
        local id = resolveName(Join(words, 1, i))
        if id then
            return id, Join(words, i + 1, #words)
        end
    end
    return nil, "notfound", text
end

-- "<itemID, item link or item name> [min] [list name]"
-- -> id, min, listName (or nil). resolveName(name) -> itemID or nil is
-- optional; without it names aren't accepted. On an unknown name returns
-- nil, "notfound", name.
function Commands.ParseAdd(text, resolveName)
    if type(text) ~= "string" then
        return nil
    end
    text = Trim(text)
    if text == "" then
        return nil
    end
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
        if digits then
            id, rest = tonumber(digits), remainder
        elseif resolveName then
            local err, name
            id, err, name = ResolveName(text, resolveName)
            if not id then
                return nil, err, name
            end
            rest = err
        else
            return nil
        end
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
    local id, min, list = Commands.ParseAdd(text, ns.ItemCache.FindByName)
    if not id and min == "notfound" then
        ns.Print(("couldn't find an item called \"%s\". Check the spelling, or shift-click"
            .. " the item or use its ID."):format(list))
        return
    end
    if not id then
        ns.Print("usage: /bc add <item name, itemID or shift-click item> [min] [list name]")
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

ns.commands.reset = function()
    ns.Checklist.ResetPosition()
    ns.Print("checklist docked to your bags again.")
end
