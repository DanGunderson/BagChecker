-- Pure: turns Data sections into a flat list of display rows.
local _, ns = ...

local Rows = {}
ns.Rows = Rows

-- sections: from Data.GetSections(). getItem(id) -> { min = n } or nil.
-- countOf(id) -> bag count. nameOf(id) -> name, or nil while loading.
function Rows.Build(sections, getItem, countOf, nameOf)
    local rows = {}
    for _, section in ipairs(sections) do
        rows[#rows + 1] = { kind = "header", text = section.name }
        for _, id in ipairs(section.itemIDs) do
            local item = getItem(id)
            if item then
                local count = countOf(id) or 0
                local name = nameOf(id)
                rows[#rows + 1] = {
                    kind = "item",
                    id = id,
                    name = name or ("Item #" .. id),
                    loading = name == nil,
                    count = count,
                    min = item.min,
                    status = ns.Status.Get(count, item.min),
                    countText = count .. " / " .. item.min,
                }
            end
        end
    end
    return rows
end
