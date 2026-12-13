describe("Rows.Build", function()
    local Rows

    before_each(function()
        local ns = {}
        LoadAddonFile("src/Status.lua", ns)
        Rows = LoadAddonFile("src/Rows.lua", ns).Rows
    end)

    local items = {
        [1] = { min = 5 },
        [2] = { min = 1 },
        [3] = { min = 4 },
    }
    local function getItem(id) return items[id] end
    local counts = { [1] = 0, [2] = 3, [3] = 2 }
    local function countOf(id) return counts[id] end
    local names = { [1] = "Flask", [2] = "Bread" }
    local function nameOf(id) return names[id] end

    it("returns no rows for no sections", function()
        assert.are.same({}, Rows.Build({}, getItem, countOf, nameOf))
    end)

    it("emits a header then one row per item, in section order", function()
        local rows = Rows.Build({
            { name = "Hyjal Summit", itemIDs = { 1, 2 } },
            { name = "General", itemIDs = { 3 } },
        }, getItem, countOf, nameOf)
        local kinds = {}
        for i, row in ipairs(rows) do
            kinds[i] = row.kind .. ":" .. (row.text or tostring(row.id))
        end
        assert.are.same({ "header:Hyjal Summit", "item:1", "item:2", "header:General", "item:3" }, kinds)
    end)

    it("fills count, min, status and the 'have / min' text", function()
        local rows = Rows.Build({ { name = "General", itemIDs = { 1, 2, 3 } } }, getItem, countOf, nameOf)
        assert.are.same({ kind = "item", id = 1, name = "Flask", count = 0, min = 5,
            status = "missing", countText = "0 / 5", loading = false }, rows[2])
        assert.are.equal("stocked", rows[3].status)
        assert.are.equal("3 / 1", rows[3].countText)
        assert.are.equal("low", rows[4].status)
    end)

    it("marks items whose name has not loaded yet", function()
        local rows = Rows.Build({ { name = "General", itemIDs = { 3 } } }, getItem, countOf, nameOf)
        assert.is_true(rows[2].loading)
        assert.are.equal("Item #3", rows[2].name)
    end)

    it("treats a nil count as 0", function()
        local rows = Rows.Build({ { name = "General", itemIDs = { 1 } } }, getItem, function() return nil end, nameOf)
        assert.are.equal(0, rows[2].count)
        assert.are.equal("missing", rows[2].status)
    end)

    it("skips IDs with no stored item", function()
        local rows = Rows.Build({ { name = "General", itemIDs = { 99, 2 } } }, getItem, countOf, nameOf)
        assert.are.equal(2, #rows)
        assert.are.equal(2, rows[2].id)
    end)
end)
