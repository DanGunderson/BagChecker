-- Minimal stand-ins for WoW globals used by the pure modules.
function strtrim(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

function wipe(t)
    for k in pairs(t) do
        t[k] = nil
    end
    return t
end
