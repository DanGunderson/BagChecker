std = "lua51"
max_line_length = 120
exclude_files = { ".luarocks/" }

-- Globals the addon defines.
globals = {
    "BagCheckDB",
    "SLASH_BAGCHECK1",
    "SLASH_BAGCHECK2",
    "SlashCmdList",
    "StaticPopupDialogs",
}

-- WoW API the addon reads.
read_globals = {
    "C_AddOns",
    "C_CVar",
    "C_Container",
    "C_EventUtils",
    "C_Item",
    "C_Timer",
    "CreateFrame",
    "EnumerateFrames",
    "GameTooltip",
    "GetBuildInfo",
    "GetScreenWidth",
    "GetTime",
    "InCombatLockdown",
    "NUM_BAG_SLOTS",
    "NUM_TOTAL_EQUIPPED_BAG_SLOTS",
    "StaticPopup_Show",
    "UIParent",
    "UISpecialFrames",
    "WOW_PROJECT_ID",
    "hooksecurefunc",
    "strtrim",
    "wipe",
}

files["spec/"] = {
    std = "+busted",
    globals = { "strtrim", "wipe", "LoadAddonFile" },
}
