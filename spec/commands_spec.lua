describe("Commands.ParseAdd", function()
    local Commands

    before_each(function()
        local ns = { commands = {} }
        Commands = LoadAddonFile("src/Commands.lua", ns).Commands
    end)

    local LINK = "|cff1eff00|Hitem:13444::::::::60:::::|h[Major Mana Potion]|h|r"

    it("parses id, min and a list name with spaces", function()
        assert.are.same({ 13444, 5, "Hyjal Summit" }, { Commands.ParseAdd("13444 5 Hyjal Summit") })
    end)

    it("parses id and min with no list", function()
        local id, min, list = Commands.ParseAdd("13444 5")
        assert.are.equal(13444, id)
        assert.are.equal(5, min)
        assert.is_nil(list)
    end)

    it("defaults min to 1 when only an id is given", function()
        local id, min, list = Commands.ParseAdd("  13444  ")
        assert.are.equal(13444, id)
        assert.are.equal(1, min)
        assert.is_nil(list)
    end)

    it("defaults min to 1 when the next word is a list name", function()
        assert.are.same({ 13444, 1, "Alchemy" }, { Commands.ParseAdd("13444 Alchemy") })
    end)

    it("accepts a shift-clicked item link instead of an id", function()
        assert.are.same({ 13444, 10, "Onyxia's Lair" }, { Commands.ParseAdd(LINK .. " 10 Onyxia's Lair") })
    end)

    it("accepts a modern quality-coded link (|cnIQ4:)", function()
        local link = "|cnIQ4:|Hitem:19019::::::::60:::::|h[Thunderfury, Blessed Blade of the Windseeker]|h|r"
        assert.are.same({ 19019, 1, "Hyjal Summit" }, { Commands.ParseAdd(link .. " Hyjal Summit") })
    end)

    it("accepts a link with no colour code", function()
        assert.are.same({ 2589, 20, nil }, { Commands.ParseAdd("|Hitem:2589::::::::60:::::|h[Linen Cloth]|h 20") })
    end)

    it("does not mistake digits in the item name for the min", function()
        local link = "|cnIQ1:|Hitem:12345::::::::60:::::|h[Elixir of 100 Truths]|h|r"
        assert.are.same({ 12345, 3, nil }, { Commands.ParseAdd(link .. " 3") })
    end)

    describe("by item name", function()
        local known = { ["arcane crystal"] = 12363, ["major mana potion"] = 13444 }
        local function resolve(name)
            return known[name:lower()]
        end

        it("resolves a typed name", function()
            assert.are.same({ 12363, 1, nil }, { Commands.ParseAdd("Arcane Crystal", resolve) })
        end)

        it("reads min and list after the name", function()
            assert.are.same({ 12363, 5, "Alchemy" }, { Commands.ParseAdd("Arcane Crystal 5 Alchemy", resolve) })
        end)

        it("uses the longest name that resolves, and the rest as the list", function()
            assert.are.same({ 13444, 1, "Hyjal Summit" },
                { Commands.ParseAdd("major mana potion Hyjal Summit", resolve) })
        end)

        it("accepts a name typed in literal brackets", function()
            assert.are.same({ 12363, 3, nil }, { Commands.ParseAdd("[Arcane Crystal] 3", resolve) })
        end)

        it("reports an unknown name", function()
            local id, err, name = Commands.ParseAdd("Mystery Rock 2", resolve)
            assert.is_nil(id)
            assert.are.equal("notfound", err)
            assert.are.equal("Mystery Rock", name)
        end)

        it("reports an unknown name when there are no numbers", function()
            local id, err, name = Commands.ParseAdd("Mystery Rock", resolve)
            assert.is_nil(id)
            assert.are.equal("notfound", err)
            assert.are.equal("Mystery Rock", name)
        end)
    end)

    it("returns nil for missing or junk input", function()
        assert.is_nil((Commands.ParseAdd("")))
        assert.is_nil((Commands.ParseAdd(nil)))
        assert.is_nil((Commands.ParseAdd("potion 5")))  -- no resolver: names can't be looked up
    end)
end)

describe("/bc reset", function()
    it("clears the saved spot and docks the panel again", function()
        local calls = {}
        local ns = {
            commands = {},
            Print = function() end,
            Checklist = { ResetPosition = function() calls[#calls + 1] = "reset" end },
        }
        LoadAddonFile("src/Commands.lua", ns)
        ns.commands.reset("")
        assert.are.same({ "reset" }, calls)
    end)
end)
