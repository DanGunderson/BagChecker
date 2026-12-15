-- Pure: maps a bag count and a minimum to a checklist state and colour.
local _, ns = ...

local Status = {}
ns.Status = Status

Status.COLORS = {
    missing = { 1.0, 0.25, 0.25 },
    low     = { 1.0, 0.82, 0.0 },
    stocked = { 0.1, 1.0, 0.1 },
}

function Status.Get(count, min)
    count = count or 0
    if count <= 0 then
        return "missing"
    end
    if count < min then
        return "low"
    end
    return "stocked"
end
