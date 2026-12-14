describe("ListMenu", function()
    local ns, Data, printed, changes

    before_each(function()
        _G.StaticPopupDialogs = {}
        printed, changes = {}, {}
        ns = {
            Print = function(msg) printed[#printed + 1] = msg end,
            Checklist = {},
            AddFrame = {
                OnListChanged = function(old, new)
                    changes[#changes + 1] = { old = old, new = new }
                end,
            },
        }
        LoadAddonFile("src/Data.lua", ns)
        LoadAddonFile("src/ListMenu.lua", ns)
        Data = ns.Data
        Data.Init(nil)
        Data.AddList("Hyjal Summit")
        Data.AddList("Alchemy")
    end)

    it("defines its popups", function()
        assert.is_table(_G.StaticPopupDialogs.BAGCHECK_RENAME_LIST)
        assert.is_table(_G.StaticPopupDialogs.BAGCHECK_DELETE_LIST)
        assert.is_table(_G.StaticPopupDialogs.BAGCHECK_DELETE_LIST_ITEMS)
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

        it("counts items only in that list", function()
            Data.AddItem(1, 1, { Alchemy = true })
            assert.are.same({ "items", "1 item is only in this list." },
                { ns.ListMenu.DeletePrompt("Alchemy") })
            Data.AddItem(2, 1, { Alchemy = true })
            assert.are.same({ "items", "2 items are only in this list." },
                { ns.ListMenu.DeletePrompt("Alchemy") })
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

        it("reports a list that no longer exists", function()
            assert.is_false(ns.ListMenu.Delete("Nope", false))
            assert.are.same({}, changes)
        end)
    end)
end)
