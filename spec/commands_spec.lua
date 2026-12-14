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

describe("Commands.Run", function()
    local ns, Commands, calls

    before_each(function()
        calls = {}
        ns = {
            commands = {},
            Print = function(msg) calls[#calls + 1] = "print:" .. msg end,
            Checklist = {
                Toggle = function() calls[#calls + 1] = "toggle" end,
                Show = function() calls[#calls + 1] = "show" end,
                Hide = function() calls[#calls + 1] = "hide" end,
            },
        }
        Commands = LoadAddonFile("src/Commands.lua", ns).Commands
        Commands.ShowHelp = function() calls[#calls + 1] = "help" end
        ns.commands.add = function(rest) calls[#calls + 1] = "add:" .. rest end
    end)

    it("shows help for a bare /bc", function()
        Commands.Run("")
        Commands.Run("   ")
        assert.are.same({ "help", "help" }, calls)
    end)

    it("shows help for /bc help", function()
        Commands.Run("help")
        assert.are.same({ "help" }, calls)
    end)

    it("toggles the panel with /bc toggle, in any case", function()
        Commands.Run("Toggle")
        assert.are.same({ "toggle" }, calls)
    end)

    it("treats /bc t as /bc toggle", function()
        Commands.Run("t")
        Commands.Run("T")
        assert.are.same({ "toggle", "toggle" }, calls)
    end)

    it("shows and hides the panel with /bc show and /bc hide", function()
        Commands.Run("show")
        Commands.Run("hide")
        assert.are.same({ "show", "hide" }, calls)
    end)

    it("passes the rest of the line to a command", function()
        Commands.Run("ADD  Major Mana Potion 5")
        assert.are.same({ "add:Major Mana Potion 5" }, calls)
    end)

    it("names an unknown command, then shows help", function()
        Commands.Run("frobnicate")
        assert.are.same({ "print:Unknown command: frobnicate", "help" }, calls)
    end)
end)

describe("Commands.HelpLines", function()
    it("lists the player commands in order, without dev ones", function()
        local ns = { commands = {} }
        local Commands = LoadAddonFile("src/Commands.lua", ns).Commands
        local text = table.concat(Commands.HelpLines(), "\n")
        local toggle = text:find("/bc toggle", 1, true)
        local add = text:find("/bc add", 1, true)
        local remove = text:find("/bc remove", 1, true)
        local reset = text:find("/bc reset", 1, true)
        local show = text:find("/bc show", 1, true)
        local hide = text:find("/bc hide", 1, true)
        assert.is_truthy(toggle and show and hide and add and remove and reset)
        assert.is_true(toggle < show and show < hide and hide < add and add < remove and remove < reset)
        assert.is_truthy(text:find("/bc t ", 1, true) or text:find("/bc t)", 1, true))
        assert.is_nil(text:find("probe", 1, true))
        assert.is_truthy(text:find("right-click", 1, true))
    end)
end)

describe("Commands.LoginMessage", function()
    local Commands

    before_each(function()
        Commands = LoadAddonFile("src/Commands.lua", { commands = {} }).Commands
    end)

    it("names the version and points to /bc", function()
        assert.are.equal("v0.1.0 loaded. Type /bc for commands.", Commands.LoginMessage("0.1.0"))
    end)

    it("leaves the version out when there isn't one", function()
        assert.are.equal("loaded. Type /bc for commands.", Commands.LoginMessage(nil))
        assert.are.equal("loaded. Type /bc for commands.", Commands.LoginMessage(""))
    end)
end)
