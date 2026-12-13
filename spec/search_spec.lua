describe("Search", function()
    local Search

    before_each(function()
        Search = LoadAddonFile("src/Search.lua", {}).Search
    end)

    describe("ParseInput", function()
        it("reads an item link with a quality colour code", function()
            assert.are.equal(13444, Search.ParseInput("|cnIQ1:|Hitem:13444::::::::60:::::|h[Major Mana Potion]|h|r"))
        end)

        it("reads an item link with a hex colour code", function()
            assert.are.equal(2589, Search.ParseInput("|cffffffff|Hitem:2589::::::::|h[Linen Cloth]|h|r"))
        end)

        it("reads an item: string", function()
            assert.are.equal(12363, Search.ParseInput("item:12363"))
            assert.are.equal(12363, Search.ParseInput("item:12363:0:0"))
        end)

        it("reads a bare ID, ignoring spaces", function()
            assert.are.equal(785, Search.ParseInput(" 785 "))
        end)

        it("returns nil for names and junk", function()
            assert.is_nil(Search.ParseInput("Arcane Crystal"))
            assert.is_nil(Search.ParseInput("12abc"))
            assert.is_nil(Search.ParseInput("0"))
            assert.is_nil(Search.ParseInput(""))
            assert.is_nil(Search.ParseInput(nil))
        end)
    end)

    describe("Filter", function()
        local items = {
            { id = 1, name = "Major Mana Potion" },
            { id = 2, name = "Linen Cloth" },
            { id = 3, name = "Mana Potion" },
        }

        it("matches substrings, ignoring case", function()
            local out = Search.Filter(items, "MANA")
            assert.are.same({ 1, 3 }, { out[1].id, out[2].id })
        end)

        it("treats the query as plain text", function()
            assert.are.same({}, Search.Filter(items, "."))
        end)

        it("returns everything for an empty query", function()
            assert.are.equal(3, #Search.Filter(items, "  "))
        end)

        it("skips items without a name yet", function()
            assert.are.same({}, Search.Filter({ { id = 9 } }, "a"))
        end)
    end)

    describe("Merge", function()
        it("lists bag items first, then database items, without duplicates", function()
            local bags = { { id = 3, name = "Mana Potion" } }
            local db = { { id = 1, name = "Major Mana Potion" }, { id = 3, name = "Mana Potion" } }
            local out = Search.Merge(bags, db, 10)
            assert.are.same({ 3, 1 }, { out[1].id, out[2].id })
            assert.is_true(out[1].inBags)
            assert.is_nil(out[2].inBags)
        end)

        it("respects the limit", function()
            local db = { { id = 1, name = "a" }, { id = 2, name = "b" }, { id = 3, name = "c" } }
            assert.are.equal(2, #Search.Merge({ { id = 9, name = "z" } }, db, 2))
        end)
    end)
end)
