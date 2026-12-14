require("spec.wow_stub")

-- Load an addon file the way WoW does: with (addonName, namespace) as varargs.
function LoadAddonFile(path, ns)
    local chunk = assert(loadfile(path))
    chunk("BagChecker", ns)
    return ns
end
