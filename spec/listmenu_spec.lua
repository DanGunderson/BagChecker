describe("ListMenu", function()
    local ns, Data, printed, changes

    before_each(function()
        _G.StaticPopupDialogs = {}
        printed, changes = {}, {}
        ns = {
            Print = function(msg) printed[#printed + 1] = msg end,
            Checklist = {},
            ItemCache = {
                NameOf = function(id)
                    return ({ [13444] = "Major Mana Potion", [13452] = "Elixir of the Mongoose" })[id]
                end,
            },
            AddFrame = {
                OnListChanged = function(old, new)
                    changes[#changes + 1] = { old = old, new = new }
                end,
            },
        }
        ns.Menu = {
            Show = function(_, title, entries) ns.shownMenu = { title = title, entries = entries } end,
        }
        LoadAddonFile("src/Data.lua", ns)
        LoadAddonFile("src/ListMenu.lua", ns)
        Data = ns.Data
        Data.Init(nil)
        Data.AddList("Hyjal Summit")
        Data.AddList("Alchemy")
    end)

    it("defines its popups", function()
        assert.is_table(_G.StaticPopupDialogs.BAGCHECKER_RENAME_LIST)
        assert.is_table(_G.StaticPopupDialogs.BAGCHECKER_DELETE_LIST)
        assert.is_table(_G.StaticPopupDialogs.BAGCHECKER_DELETE_LIST_ITEMS)
        assert.is_table(_G.StaticPopupDialogs.BAGCHECKER_DELETE_GENERAL)
    end)

    it("words the General popup as a question, with Remove and Cancel", function()
        local general = _G.StaticPopupDialogs.BAGCHECKER_DELETE_GENERAL
        assert.are.equal('Are you sure you want to delete the "General" list?\n\nDETAIL\n\n'
            .. "These items will no longer be tracked.", general.text:format("General", "DETAIL"))
        assert.are.equal("Remove items and list", general.button1)
        assert.are.equal("Cancel", general.button2)
        assert.is_nil(general.button3)
    end)

    it("words the Delete popups as a question naming the list", function()
        local plain = _G.StaticPopupDialogs.BAGCHECKER_DELETE_LIST
        local items = _G.StaticPopupDialogs.BAGCHECKER_DELETE_LIST_ITEMS
        assert.are.equal('Are you sure you want to delete the "stuff" list?', plain.text:format("stuff"))
        assert.are.equal('Are you sure you want to delete the "stuff" list?\n\nDETAIL\n\n'
            .. "Move these items to another list or delete them altogether?",
            items.text:format("stuff", "DETAIL"))
        assert.are.same({ "Move items to General", "Remove items and list", "Cancel" },
            { items.button1, items.button3, items.button2 })
    end)

    describe("Rename", function()
        it("renames, reports it and tells the Add window", function()
            assert.is_true(ns.ListMenu.Rename("Alchemy", "  Flasks "))
            assert.are.same({ "Hyjal Summit", "Flasks" }, Data.GetLists())
            assert.are.same({ { old = "Alchemy", new = "Flasks" } }, changes)
            assert.are.equal("Renamed Alchemy to Flasks.", printed[1])
        end)

        it("refuses a taken name and says why", function()
            assert.is_false(ns.ListMenu.Rename("Alchemy", " hyjal summit "))
            assert.are.equal("There's already a list called hyjal summit.", printed[1])
            assert.are.same({}, changes)
        end)

        it("refuses General and empty names", function()
            assert.is_false(ns.ListMenu.Rename("Alchemy", "general"))
            assert.is_false(ns.ListMenu.Rename("Alchemy", "   "))
            assert.are.equal(2, #printed)
            assert.are.same({ "Hyjal Summit", "Alchemy" }, Data.GetLists())
        end)

        it("does nothing visible when the name is unchanged", function()
            assert.is_true(ns.ListMenu.Rename("Alchemy", "Alchemy"))
            assert.are.same({}, printed)
            assert.are.same({}, changes)
        end)
    end)

    describe("DeletePrompt", function()
        it("is plain when no item would be left without a list", function()
            Data.AddItem(1, 1, { Alchemy = true, ["Hyjal Summit"] = true })
            assert.are.equal("plain", ns.ListMenu.DeletePrompt("Alchemy"))
        end)

        it("names the one item only in that list", function()
            Data.AddItem(13444, 1, { Alchemy = true })
            assert.are.same({ "items", "1 item is only in this list:\n\nMajor Mana Potion", 0 },
                { ns.ListMenu.DeletePrompt("Alchemy") })
        end)

        it("names several items, sorted, one per line", function()
            Data.AddItem(13444, 1, { Alchemy = true })
            Data.AddItem(13452, 1, { Alchemy = true })
            Data.AddItem(99999, 1, { Alchemy = true })
            assert.are.same({ "items",
                "3 items are only in this list:\n\nElixir of the Mongoose\nitem #99999\nMajor Mana Potion", 1 },
                { ns.ListMenu.DeletePrompt("Alchemy") })
        end)

        it("says how many names are still loading", function()
            Data.AddItem(13444, 1, { Alchemy = true })
            Data.AddItem(99999, 1, { Alchemy = true })
            local _, _, loading = ns.ListMenu.DeletePrompt("Alchemy")
            assert.are.equal(1, loading)
        end)

        it("names General's items (the ones with no list)", function()
            Data.AddItem(13444, 1, {})
            Data.AddItem(13452, 1, { Alchemy = true })
            assert.are.same({ "items", "1 item is only in this list:\n\nMajor Mana Potion", 0 },
                { ns.ListMenu.DeletePrompt("General") })
        end)

        it("shows at most ten names, then how many more", function()
            for id = 1, 12 do
                Data.AddItem(id, 1, { Alchemy = true })
            end
            local _, detail = ns.ListMenu.DeletePrompt("Alchemy")
            local lines = {}
            for line in detail:gmatch("[^\n]+") do
                lines[#lines + 1] = line
            end
            assert.are.equal(12, #lines)   -- count line, 10 names, "...and 2 more"
            assert.are.equal("12 items are only in this list:", lines[1])
            assert.are.equal("item #1", lines[2])
            assert.are.equal("...and 2 more", lines[12])
        end)
    end)

    describe("Delete", function()
        it("moves items to General by default", function()
            Data.AddItem(1, 1, { Alchemy = true })
            assert.is_true(ns.ListMenu.Delete("Alchemy", false))
            assert.is_not_nil(Data.GetItem(1))
            assert.are.equal("Deleted the list Alchemy; moved 1 item to General.", printed[1])
            assert.are.same({ { old = "Alchemy" } }, changes)
        end)

        it("removes items when asked", function()
            Data.AddItem(1, 1, { Alchemy = true })
            Data.AddItem(2, 1, { Alchemy = true })
            assert.is_true(ns.ListMenu.Delete("Alchemy", true))
            assert.is_nil(Data.GetItem(1))
            assert.are.equal("Deleted the list Alchemy and stopped tracking 2 items.", printed[1])
        end)

        it("deletes General by removing its items", function()
            Data.AddItem(1, 1, {})
            Data.AddItem(2, 1, { Alchemy = true })
            assert.is_true(ns.ListMenu.Delete("General", true))
            assert.is_nil(Data.GetItem(1))
            assert.is_not_nil(Data.GetItem(2))
            assert.are.equal("Deleted the list General and stopped tracking 1 item.", printed[1])
            assert.are.same({ { old = "General" } }, changes)
        end)

        it("reports an empty General", function()
            assert.is_false(ns.ListMenu.Delete("General", true))
            assert.are.equal("General has no items.", printed[1])
            assert.are.same({}, changes)
        end)

        it("reports a list that no longer exists", function()
            assert.is_false(ns.ListMenu.Delete("Nope", false))
            assert.are.same({}, changes)
        end)
    end)

    describe("Open", function()
        local function texts()
            local t = {}
            for i, entry in ipairs(ns.shownMenu.entries) do
                t[i] = entry.text
            end
            return t
        end

        local function click(text)
            for _, entry in ipairs(ns.shownMenu.entries) do
                if entry.text == text then
                    entry.onClick()
                    return
                end
            end
            error("no menu entry " .. text)
        end

        it("offers only the moves that are possible", function()
            Data.AddList("Barrow Deeps")
            ns.ListMenu.Open({}, "Hyjal Summit")
            assert.are.same({ "Rename", "Move down", "Sort A-Z", "Delete" }, texts())
            ns.ListMenu.Open({}, "Alchemy")
            assert.are.same({ "Rename", "Move up", "Move down", "Sort A-Z", "Delete" }, texts())
            ns.ListMenu.Open({}, "Barrow Deeps")
            assert.are.same({ "Rename", "Move up", "Sort A-Z", "Delete" }, texts())
        end)

        it("moves a list and tells the windows", function()
            ns.ListMenu.Open({}, "Alchemy")
            click("Move up")
            assert.are.same({ "Alchemy", "Hyjal Summit" }, Data.GetLists())
            assert.are.same({ {} }, changes)
        end)

        it("skips lists with no items when opened from the checklist", function()
            Data.AddList("Barrow Deeps")
            Data.AddItem(1, 1, { ["Hyjal Summit"] = true })
            Data.AddItem(2, 1, { ["Barrow Deeps"] = true })
            ns.ListMenu.Open({}, "Barrow Deeps", true)
            assert.are.same({ "Rename", "Move up", "Sort A-Z", "Delete" }, texts())
            click("Move up")
            assert.are.same({ "Barrow Deeps", "Hyjal Summit", "Alchemy" }, Data.GetLists())
        end)

        it("sorts the lists A-Z", function()
            ns.ListMenu.Open({}, "Alchemy")
            click("Sort A-Z")
            assert.are.same({ "Alchemy", "Hyjal Summit" }, Data.GetLists())
            assert.are.same({ {} }, changes)
        end)

        it("leaves out Sort A-Z and moves when there's only one list", function()
            Data.DeleteList("Alchemy")
            ns.ListMenu.Open({}, "Hyjal Summit")
            assert.are.same({ "Rename", "Delete" }, texts())
        end)

        it("gives General only Delete", function()
            ns.ListMenu.Open({}, "General")
            assert.are.same({ "Delete" }, texts())
        end)
    end)
end)
