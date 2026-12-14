describe("ItemDB", function()
    local ItemDB

    -- Same shape as the generated BagChecker_Data/ItemDB.lua, sorted by name.
    local FIXTURE = {
        build = "test",
        names = {
            "arcane crystal", "elixir of fortitude", "elixir of the mongoose",
            "greater arcane elixir", "linen cloth", "major mana potion", "mana potion",
        },
        display = {
            "Arcane Crystal", "Elixir of Fortitude", "Elixir of the Mongoose",
            "Greater Arcane Elixir", "Linen Cloth", "Major Mana Potion", "Mana Potion",
        },
        ids = { 12363, 3825, 13452, 13454, 2589, 13444, 3827 },
        alts = { [5] = { 1111 } },
    }

    local function names(results)
        local out = {}
        for i, r in ipairs(results) do
            out[i] = r.name
        end
        return out
    end

    before_each(function()
        ItemDB = LoadAddonFile("src/ItemDB.lua", {}).ItemDB
        ItemDB.SetData(FIXTURE)
    end)

    describe("FindExact", function()
        it("finds an item by exact name, ignoring case", function()
            assert.are.equal(12363, ItemDB.FindExact("Arcane Crystal"))
            assert.are.equal(12363, ItemDB.FindExact("ARCANE CRYSTAL"))
        end)

        it("ignores surrounding spaces", function()
            assert.are.equal(2589, ItemDB.FindExact("  Linen Cloth "))
        end)

        it("returns the primary ID when a name has alternates", function()
            assert.are.equal(2589, ItemDB.FindExact("linen cloth"))
        end)

        it("does not match partial names", function()
            assert.is_nil(ItemDB.FindExact("Arcane"))
            assert.is_nil(ItemDB.FindExact(""))
        end)
    end)

    describe("Search", function()
        it("returns prefix matches before other substring matches", function()
            assert.are.same({ "Mana Potion", "Major Mana Potion" }, names(ItemDB.Search("mana")))
        end)

        it("orders matches alphabetically within each group", function()
            assert.are.same({ "Elixir of Fortitude", "Elixir of the Mongoose", "Greater Arcane Elixir" },
                names(ItemDB.Search("elixir")))
        end)

        it("ignores case and returns id with the in-game name", function()
            local results = ItemDB.Search("ARCANE")
            assert.are.same({ id = 12363, name = "Arcane Crystal" }, results[1])
            assert.are.equal("Greater Arcane Elixir", results[2].name)
        end)

        it("respects the limit", function()
            assert.are.equal(2, #ItemDB.Search("e", 2))
        end)

        it("treats the query as plain text, not a pattern", function()
            assert.are.same({}, ItemDB.Search("."))
            assert.are.same({}, ItemDB.Search("%a"))
        end)

        it("returns nothing for an empty query", function()
            assert.are.same({}, ItemDB.Search("   "))
        end)
    end)

    describe("without data", function()
        it("finds nothing and does not error", function()
            ItemDB.SetData(nil)
            assert.is_nil(ItemDB.FindExact("Arcane Crystal"))
            assert.are.same({}, ItemDB.Search("arcane"))
        end)
    end)

    describe("Ensure", function()
        it("loads the data addon once and uses its global", function()
            ItemDB = LoadAddonFile("src/ItemDB.lua", {}).ItemDB
            local loads = 0
            ItemDB.SetLoader(function()
                loads = loads + 1
                return FIXTURE
            end)
            assert.is_true(ItemDB.Ensure())
            assert.is_true(ItemDB.Ensure())
            assert.are.equal(1, loads)
            assert.are.equal(13444, ItemDB.FindExact("major mana potion"))
        end)

        it("reports failure when the data addon can't load, and doesn't retry", function()
            ItemDB = LoadAddonFile("src/ItemDB.lua", {}).ItemDB
            local loads = 0
            ItemDB.SetLoader(function()
                loads = loads + 1
                return nil
            end)
            assert.is_false(ItemDB.Ensure())
            assert.is_false(ItemDB.Ensure())
            assert.are.equal(1, loads)
        end)
    end)
end)
