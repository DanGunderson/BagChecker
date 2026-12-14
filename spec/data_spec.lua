describe("Data", function()
    local Data

    local function set(...)
        local s = {}
        for _, v in ipairs({ ... }) do
            s[v] = true
        end
        return s
    end

    local function sectionNames(sections)
        local names = {}
        for _, section in ipairs(sections) do
            names[#names + 1] = section.name
        end
        return names
    end

    before_each(function()
        Data = LoadAddonFile("src/Data.lua", {}).Data
        Data.Init(nil)
    end)

    describe("Init", function()
        it("creates an empty version 1 DB when given nil", function()
            local db = Data.Init(nil)
            assert.are.equal(1, db.version)
            assert.are.same({}, db.lists)
            assert.are.same({}, db.items)
        end)

        it("keeps an existing DB", function()
            local db = Data.Init(nil)
            Data.AddList("Alchemy")
            Data.AddItem(13444, 5, {})
            local again = Data.Init(db)
            assert.are.equal(db, again)
            assert.are.same({ "Alchemy" }, again.lists)
            assert.is_true(Data.IsTracked(13444))
        end)

        it("repairs a DB with missing tables", function()
            local db = Data.Init({ version = 1 })
            assert.are.same({}, db.items)
            assert.are.same({}, db.lists)
        end)
    end)

    describe("presets", function()
        it("offers the Forever raids", function()
            assert.are.same({ "Barrow Deeps", "Hyjal Summit", "Onyxia's Lair" }, Data.GetPresets().raids)
        end)

        it("offers the professions", function()
            local professions = Data.GetPresets().professions
            assert.are.equal("Alchemy", professions[1])
            assert.are.equal(12, #professions)
        end)

        it("returns copies the caller can't change", function()
            Data.GetPresets().raids[1] = "changed"
            assert.are.equal("Barrow Deeps", Data.GetPresets().raids[1])
        end)

        it("are not added as lists automatically", function()
            assert.are.same({}, Data.GetLists())
        end)
    end)

    describe("GetUnusedPresets", function()
        it("leaves out presets already added as lists, ignoring case", function()
            Data.AddList("hyjal summit")
            Data.AddList("Alchemy")
            local unused = Data.GetUnusedPresets()
            assert.are.same({ "Barrow Deeps", "Onyxia's Lair" }, unused.raids)
            assert.are.equal(11, #unused.professions)
            assert.are.equal("Blacksmithing", unused.professions[1])
        end)
    end)

    describe("ParseMin", function()
        it("accepts whole numbers of 1 or more", function()
            assert.are.equal(1, Data.ParseMin("1"))
            assert.are.equal(20, Data.ParseMin(" 20 "))
        end)

        it("rejects zero, negatives, decimals and junk", function()
            assert.is_nil(Data.ParseMin("0"))
            assert.is_nil(Data.ParseMin("-3"))
            assert.is_nil(Data.ParseMin("2.5"))
            assert.is_nil(Data.ParseMin("abc"))
            assert.is_nil(Data.ParseMin(""))
            assert.is_nil(Data.ParseMin(nil))
        end)
    end)

    describe("AddList", function()
        it("appends a trimmed list name in creation order", function()
            assert.are.equal("Hyjal Summit", Data.AddList("  Hyjal Summit "))
            assert.are.equal("Alchemy", Data.AddList("Alchemy"))
            assert.are.same({ "Hyjal Summit", "Alchemy" }, Data.GetLists())
        end)

        it("returns the existing name for a case-insensitive duplicate", function()
            Data.AddList("Hyjal Summit")
            assert.are.equal("Hyjal Summit", Data.AddList("hyjal summit"))
            assert.are.equal(1, #Data.GetLists())
        end)

        it("rejects empty names and the reserved General name", function()
            assert.is_nil((Data.AddList("   ")))
            assert.is_nil((Data.AddList("general")))
            assert.are.same({}, Data.GetLists())
        end)

        it("returns a copy from GetLists", function()
            Data.AddList("Alchemy")
            Data.GetLists()[1] = "changed"
            assert.are.equal("Alchemy", Data.GetLists()[1])
        end)
    end)

    describe("AddItem", function()
        it("tracks an item with a min and lists", function()
            Data.AddList("Hyjal Summit")
            assert.is_true(Data.AddItem(13444, 5, set("Hyjal Summit")))
            assert.are.same({ min = 5, lists = set("Hyjal Summit") }, Data.GetItem(13444))
        end)

        it("clamps min to a whole number of at least 1", function()
            Data.AddItem(1, 0, {})
            Data.AddItem(2, -3, {})
            Data.AddItem(3, 2.7, {})
            assert.are.equal(1, Data.GetItem(1).min)
            assert.are.equal(1, Data.GetItem(2).min)
            assert.are.equal(2, Data.GetItem(3).min)
        end)

        it("normalises list name case and creates unknown lists", function()
            Data.AddList("Hyjal Summit")
            Data.AddItem(13444, 1, set("hyjal summit", "Alchemy"))
            assert.are.same(set("Hyjal Summit", "Alchemy"), Data.GetItem(13444).lists)
            assert.are.same({ "Hyjal Summit", "Alchemy" }, Data.GetLists())
        end)

        it("refuses an already-tracked item", function()
            Data.AddItem(13444, 1, {})
            local ok, err = Data.AddItem(13444, 9, {})
            assert.is_false(ok)
            assert.are.equal("exists", err)
            assert.are.equal(1, Data.GetItem(13444).min)
        end)

        it("refuses an invalid item ID", function()
            assert.is_false((Data.AddItem(0, 1, {})))
            assert.is_false((Data.AddItem("abc", 1, {})))
            assert.is_false((Data.AddItem(1.5, 1, {})))
        end)

        it("does not keep a reference to the caller's list set", function()
            local lists = set("Hyjal Summit")
            Data.AddItem(13444, 1, lists)
            lists["Alchemy"] = true
            assert.are.same(set("Hyjal Summit"), Data.GetItem(13444).lists)
        end)
    end)

    describe("UpdateItem", function()
        it("changes min and lists of a tracked item", function()
            Data.AddItem(13444, 1, set("Hyjal Summit"))
            assert.is_true(Data.UpdateItem(13444, 4, set("Alchemy")))
            assert.are.same({ min = 4, lists = set("Alchemy") }, Data.GetItem(13444))
        end)

        it("refuses an untracked item", function()
            local ok, err = Data.UpdateItem(999, 1, {})
            assert.is_false(ok)
            assert.are.equal("missing", err)
        end)
    end)

    describe("RemoveItem", function()
        it("stops tracking the item", function()
            Data.AddItem(13444, 1, {})
            assert.is_true(Data.RemoveItem(13444))
            assert.is_false(Data.IsTracked(13444))
            assert.is_nil(Data.GetItem(13444))
        end)

        it("returns false for an untracked item", function()
            assert.is_false(Data.RemoveItem(999))
        end)
    end)

    describe("GetSections", function()
        it("is empty when nothing is tracked", function()
            assert.are.same({}, Data.GetSections())
        end)

        it("orders lists by creation, skips empty lists, and puts General last", function()
            Data.AddList("Barrow Deeps")
            Data.AddList("Hyjal Summit")
            Data.AddList("Alchemy")
            Data.AddItem(1, 1, {})
            Data.AddItem(2, 1, set("Alchemy"))
            Data.AddItem(3, 1, set("Barrow Deeps"))
            assert.are.same({ "Barrow Deeps", "Alchemy", "General" }, sectionNames(Data.GetSections()))
        end)

        it("lists an item in every list it belongs to", function()
            Data.AddItem(7, 1, set("Barrow Deeps", "Hyjal Summit"))
            local sections = Data.GetSections()
            assert.are.equal(2, #sections)
            assert.are.same({ 7 }, sections[1].itemIDs)
            assert.are.same({ 7 }, sections[2].itemIDs)
        end)

        it("sorts items by ID by default and by name when a lookup is given", function()
            Data.AddItem(30, 1, {})
            Data.AddItem(10, 1, {})
            Data.AddItem(20, 1, {})
            assert.are.same({ 10, 20, 30 }, Data.GetSections()[1].itemIDs)

            local names = { [10] = "Zesty Clam", [20] = "Arcane Elixir", [30] = "Mana Potion" }
            local byName = Data.GetSections(function(id) return names[id] end)
            assert.are.same({ 20, 30, 10 }, byName[1].itemIDs)
        end)

        it("falls back to ID order for items whose name is not loaded yet", function()
            Data.AddItem(5, 1, {})
            Data.AddItem(3, 1, {})
            local sections = Data.GetSections(function() return nil end)
            assert.are.same({ 3, 5 }, sections[1].itemIDs)
        end)
    end)

    describe("RenameList", function()
        before_each(function()
            Data.AddList("Raid")
            Data.AddList("Alchemy")
            Data.AddList("Cooking")
            Data.AddItem(1, 1, set("Alchemy"))
            Data.AddItem(2, 1, set("Alchemy", "Raid"))
        end)

        it("renames in place, keeping the order", function()
            assert.are.equal("Potions", Data.RenameList("alchemy", " Potions "))
            assert.are.same({ "Raid", "Potions", "Cooking" }, Data.GetLists())
        end)

        it("moves items to the new name", function()
            Data.RenameList("Alchemy", "Potions")
            assert.are.same(set("Potions"), Data.GetItem(1).lists)
            assert.are.same(set("Potions", "Raid"), Data.GetItem(2).lists)
            assert.are.same({ "Raid", "Potions" }, sectionNames(Data.GetSections()))
        end)

        it("allows changing only the capitalisation", function()
            assert.are.equal("ALCHEMY", Data.RenameList("Alchemy", "ALCHEMY"))
            assert.are.same(set("ALCHEMY"), Data.GetItem(1).lists)
        end)

        it("refuses bad names and leaves everything unchanged", function()
            local cases = { { "Cooking", "exists" }, { "general", "reserved" }, { "  ", "empty" } }
            for _, case in ipairs(cases) do
                local name, reason = Data.RenameList("Alchemy", case[1])
                assert.is_nil(name)
                assert.are.equal(case[2], reason)
            end
            assert.are.same({ "Raid", "Alchemy", "Cooking" }, Data.GetLists())
            assert.are.same(set("Alchemy"), Data.GetItem(1).lists)
        end)

        it("reports a missing list", function()
            local name, reason = Data.RenameList("Fishing", "Fish")
            assert.is_nil(name)
            assert.are.equal("missing", reason)
        end)
    end)

    describe("ItemsOnlyIn", function()
        it("lists items whose only list is this one, sorted", function()
            Data.AddItem(5, 1, set("Alchemy"))
            Data.AddItem(2, 1, set("Alchemy"))
            Data.AddItem(3, 1, set("Alchemy", "Raid"))
            Data.AddItem(4, 1, {})
            assert.are.same({ 2, 5 }, Data.ItemsOnlyIn("alchemy"))
            assert.are.same({}, Data.ItemsOnlyIn("Raid"))
            assert.are.same({}, Data.ItemsOnlyIn("Nope"))
        end)
    end)

    describe("DeleteList", function()
        before_each(function()
            Data.AddList("Raid")
            Data.AddItem(1, 1, set("Alchemy"))
            Data.AddItem(2, 1, set("Alchemy", "Raid"))
            Data.AddItem(3, 1, {})
        end)

        it("moves items only in that list to General by default", function()
            assert.is_true(Data.DeleteList("alchemy"))
            assert.are.same({ "Raid" }, Data.GetLists())
            assert.are.same({}, Data.GetItem(1).lists)
            assert.are.same(set("Raid"), Data.GetItem(2).lists)
            assert.are.same({ "Raid", "General" }, sectionNames(Data.GetSections()))
        end)

        it("removes items only in that list when asked", function()
            assert.is_true(Data.DeleteList("Alchemy", true))
            assert.is_false(Data.IsTracked(1))
            assert.are.same(set("Raid"), Data.GetItem(2).lists)
            assert.is_true(Data.IsTracked(3))
        end)

        it("reports a missing list", function()
            local ok, reason = Data.DeleteList("Fishing")
            assert.is_false(ok)
            assert.are.equal("missing", reason)
        end)
    end)

    describe("panel settings", function()
        it("defaults to shown and docked", function()
            assert.are.same({ hidden = false }, Data.GetPanel())
        end)

        it("fills in defaults for an older save, keeping its data", function()
            local db = Data.Init({ version = 1, lists = { "Raid" }, items = { [7] = { min = 2, lists = {} } } })
            assert.are.same({ hidden = false }, db.panel)
            assert.are.same({ "Raid" }, Data.GetLists())
            assert.is_true(Data.IsTracked(7))
        end)

        it("stores the hidden flag and position", function()
            Data.SetPanelHidden(true)
            Data.SetPanelPos({ "TOPLEFT", "BOTTOMLEFT", 100.5, 200 })
            assert.are.same({ hidden = true, pos = { "TOPLEFT", "BOTTOMLEFT", 100.5, 200 } }, Data.GetPanel())
            Data.SetPanelPos(nil)
            assert.is_nil(Data.GetPanel().pos)
        end)

        it("returns copies the caller can't change", function()
            Data.SetPanelPos({ "CENTER", "CENTER", 0, 0 })
            Data.GetPanel().pos[3] = 999
            assert.are.equal(0, Data.GetPanel().pos[3])
        end)

        it("refuses a malformed position and keeps the old one", function()
            Data.SetPanelPos({ "TOPLEFT", "BOTTOMLEFT", 10, 20 })
            assert.is_false(Data.SetPanelPos({ "TOPLEFT", "BOTTOMLEFT", "x", 20 }))
            assert.is_false(Data.SetPanelPos({ "TOPLEFT", nil, 10, 20 }))
            assert.is_false(Data.SetPanelPos({ "TOPLEFT", "BOTTOMLEFT", 0 / 0, 20 }))
            assert.is_false(Data.SetPanelPos({ "TOPLEFT", "BOTTOMLEFT", math.huge, 20 }))
            assert.are.same({ "TOPLEFT", "BOTTOMLEFT", 10, 20 }, Data.GetPanel().pos)
        end)

        it("drops a malformed saved position on load", function()
            local db = Data.Init({ version = 1, lists = {}, items = {},
                panel = { hidden = true, pos = { "TOPLEFT", 5 } } })
            assert.is_nil(db.panel.pos)
            assert.is_true(db.panel.hidden)
        end)
    end)
end)
