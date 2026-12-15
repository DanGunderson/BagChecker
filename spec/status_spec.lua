describe("Status", function()
    local Status

    before_each(function()
        Status = LoadAddonFile("src/Status.lua", {}).Status
    end)

    describe("Get", function()
        it("is missing at 0", function()
            assert.are.equal("missing", Status.Get(0, 5))
        end)

        it("is low between 1 and min - 1", function()
            assert.are.equal("low", Status.Get(1, 5))
            assert.are.equal("low", Status.Get(4, 5))
        end)

        it("is stocked at exactly min", function()
            assert.are.equal("stocked", Status.Get(5, 5))
        end)

        it("is stocked above min", function()
            assert.are.equal("stocked", Status.Get(20, 5))
        end)

        it("goes straight from missing to stocked when min is 1", function()
            assert.are.equal("missing", Status.Get(0, 1))
            assert.are.equal("stocked", Status.Get(1, 1))
        end)

        it("treats nil count as missing", function()
            assert.are.equal("missing", Status.Get(nil, 3))
        end)
    end)

    describe("COLORS", function()
        it("has red, yellow and green for the three states", function()
            assert.are.same({ 1.0, 0.25, 0.25 }, Status.COLORS.missing)
            assert.are.same({ 1.0, 0.82, 0.0 }, Status.COLORS.low)
            assert.are.same({ 0.1, 1.0, 0.1 }, Status.COLORS.stocked)
        end)
    end)
end)
