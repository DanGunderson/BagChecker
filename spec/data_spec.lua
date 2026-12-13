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
end)
