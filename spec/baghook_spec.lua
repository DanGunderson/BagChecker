describe("BagHook", function()
    local BagHook

    -- Fake bag frame: only the methods PickDockTarget reads. "shown" means visible on screen.
    local function bag(name, shown, left, top)
        return {
            name = name,
            IsVisible = function() return shown end,
            GetLeft = function() return left end,
            GetTop = function() return top end,
        }
    end

    before_each(function()
        BagHook = LoadAddonFile("src/BagHook.lua", {}).BagHook
    end)

    describe("PickDockTarget", function()
        it("returns nil when no bag is shown", function()
            local combined = bag("combined", false, 1500, 600)
            local frames = { bag("b1", false, 1700, 400) }
            assert.is_nil(BagHook.PickDockTarget(combined, frames))
        end)

        it("prefers the combined bag when it is shown", function()
            local combined = bag("combined", true, 1500, 600)
            local frames = { bag("b1", true, 1200, 400) }
            assert.are.equal("combined", BagHook.PickDockTarget(combined, frames).name)
        end)

        it("picks the leftmost shown individual bag", function()
            local frames = {
                bag("b1", true, 1700, 300),
                bag("b2", true, 1500, 500),
                bag("b3", false, 900, 500),
            }
            assert.are.equal("b2", BagHook.PickDockTarget(nil, frames).name)
        end)

        it("picks the top bag when several share the leftmost column", function()
            local frames = {
                bag("low", true, 1500, 300),
                bag("high", true, 1500.4, 700),
                bag("right", true, 1700, 900),
            }
            assert.are.equal("high", BagHook.PickDockTarget(nil, frames).name)
        end)

        it("skips shown frames that have no position yet", function()
            local frames = {
                bag("nopos", true, nil, nil),
                bag("ok", true, 1600, 500),
            }
            assert.are.equal("ok", BagHook.PickDockTarget(nil, frames).name)
        end)
    end)

    describe("IsAddonBagName", function()
        it("matches Baganator backpack windows", function()
            assert.is_true(BagHook.IsAddonBagName("Baganator_SingleViewBackpackViewFrame"))
            assert.is_true(BagHook.IsAddonBagName("Baganator_CategoryViewBackpackViewFrameblizzard"))
        end)

        it("matches Bagnon inventory windows", function()
            assert.is_true(BagHook.IsAddonBagName("BagnonInventoryFrame1"))
            assert.is_true(BagHook.IsAddonBagName("BagnonFrameinventory"))
        end)

        it("ignores bank windows and unrelated frames", function()
            assert.is_false(BagHook.IsAddonBagName("Baganator_SingleViewBankViewFrame"))
            assert.is_false(BagHook.IsAddonBagName("BagnonFramebank"))
            assert.is_false(BagHook.IsAddonBagName("ContainerFrame1"))
            assert.is_false(BagHook.IsAddonBagName(nil))
        end)
    end)

    describe("PickDockTarget with bag addons", function()
        local function addonBag(name, shown, w, h)
            local f = bag(name, shown, 1400, 700)
            f.GetWidth = function() return w end
            f.GetHeight = function() return h end
            return f
        end

        it("uses the largest shown addon window when no Blizzard bag is open", function()
            local addonFrames = {
                addonBag("searchbox", true, 200, 20),
                addonBag("window", true, 500, 600),
                addonBag("hidden", false, 900, 900),
            }
            assert.are.equal("window", BagHook.PickDockTarget(nil, {}, addonFrames).name)
        end)

        it("still prefers an open Blizzard bag", function()
            local frames = { bag("b1", true, 1700, 400) }
            local addonFrames = { addonBag("window", true, 500, 600) }
            assert.are.equal("b1", BagHook.PickDockTarget(nil, frames, addonFrames).name)
        end)

        it("returns nil when the addon windows are hidden", function()
            local addonFrames = { addonBag("window", false, 500, 600) }
            assert.is_nil(BagHook.PickDockTarget(nil, {}, addonFrames))
        end)
    end)

    describe("CollectAddonFrames", function()
        local function frame()
            return { GetObjectType = function() return "Frame" end, IsForbidden = function() return false end }
        end

        -- Like XPerl's frame: any method call throws, even IsForbidden.
        local function untouchable()
            return setmetatable({}, { __index = function() error("Attempt to access forbidden object") end })
        end

        it("finds bag addon windows by their global names", function()
            local window = frame()
            local found = BagHook.CollectAddonFrames({
                Baganator_SingleViewBackpackViewFrameblizzard = window,
                PlayerFrame = frame(),
            })
            assert.are.same({ window }, found)
        end)

        it("never touches globals whose names don't match", function()
            local found
            assert.has_no.errors(function()
                found = BagHook.CollectAddonFrames({ XPerl_Globals = untouchable(), BagnonInventoryFrame1 = frame() })
            end)
            assert.are.equal(1, #found)
        end)

        it("ignores matching names that aren't frames", function()
            local found = BagHook.CollectAddonFrames({
                BagnonInventorySettings = { enabled = true },
                Baganator_BackpackLabel = "text",
            })
            assert.are.same({}, found)
        end)

        it("skips forbidden frames", function()
            local forbidden = frame()
            forbidden.IsForbidden = function() return true end
            assert.are.same({}, BagHook.CollectAddonFrames({ BagnonInventoryFrame1 = forbidden }))
        end)
    end)

    describe("ShouldScan", function()
        it("scans only when a bag addon is loaded and nothing is cached", function()
            assert.is_true(BagHook.ShouldScan(0, true))
            assert.is_false(BagHook.ShouldScan(1, true))
            assert.is_false(BagHook.ShouldScan(0, false))
        end)
    end)

    describe("ShouldFlip", function()
        it("flips when the panel would run off the left edge", function()
            assert.is_true(BagHook.ShouldFlip(100, 240))
        end)

        it("does not flip when there is room on the left", function()
            assert.is_false(BagHook.ShouldFlip(1500, 240))
            assert.is_false(BagHook.ShouldFlip(240, 240))
        end)
    end)

    describe("ToggleAction", function()
        it("closes a floating panel first, whatever the bags are doing", function()
            assert.are.equal("unfloat", BagHook.ToggleAction(true, true, false))
            assert.are.equal("unfloat", BagHook.ToggleAction(true, false, true))
        end)

        it("hides or shows the docked panel while bags are open", function()
            assert.are.equal("hide", BagHook.ToggleAction(false, true, false))
            assert.are.equal("show", BagHook.ToggleAction(false, true, true))
        end)

        it("floats the panel when bags are closed, even if hidden", function()
            assert.are.equal("float", BagHook.ToggleAction(false, false, false))
            assert.are.equal("float", BagHook.ToggleAction(false, false, true))
        end)
    end)

    describe("ShowHidePlan", function()
        it("show clears hidden, and floats the panel only when bags are closed", function()
            assert.are.same({ hidden = false, float = nil }, BagHook.ShowHidePlan(true, false, true))
            assert.are.same({ hidden = false, float = "open" }, BagHook.ShowHidePlan(true, false, false))
            assert.are.same({ hidden = false, float = nil }, BagHook.ShowHidePlan(true, true, false))
        end)

        it("hide sets hidden, and closes a floating panel", function()
            assert.are.same({ hidden = true, float = nil }, BagHook.ShowHidePlan(false, false, true))
            assert.are.same({ hidden = true, float = nil }, BagHook.ShowHidePlan(false, false, false))
            assert.are.same({ hidden = true, float = "close" }, BagHook.ShowHidePlan(false, true, true))
        end)
    end)
end)
