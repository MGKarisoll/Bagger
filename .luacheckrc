-- luacheck configuration for Bagger (WoW Forever client, Lua 5.1).
std = "lua51"

-- Addon code: the WoW API is available here and only here.
files["Bagger/"] = {
    -- Globals the addon defines or must define for the game.
    globals = {
        "BaggerFrame",
        "BaggerDB",
        "SLASH_BAGGER1",
        "SlashCmdList",
        "UISpecialFrames",
    },

    -- WoW API the addon reads (never assigns).
    read_globals = {
        "C_Container",
        "C_Timer",
        "CreateFrame",
        "GetBuildInfo",
        "GetLocale",
        "GetMoney",
        "GetItemInfo",
        "GetItemInfoInstant",
        "GetContainerNumSlots",
        "GetContainerItemInfo",
        "GetContainerItemLink",
        "GetContainerItemQuestInfo",
        "GetContainerItemCooldown",
        "GetContainerNumFreeSlots",
        "GetRealmName",
        "UnitName",
        "InCombatLockdown",
        "hooksecurefunc",
        "MoneyFrame_Update",
        "MoneyFrame_SetType",
        "NUM_BAG_SLOTS",
        "NUM_CONTAINER_FRAMES",
        "UIParent",
        "GameTooltip",
        "SetItemButtonTexture",
        "SetItemButtonCount",
        "SetItemButtonDesaturated",
        "SetItemButtonQuality",
        "CooldownFrame_Set",
        "ContainerFrame_UpdateCooldown",
        "debugprofilestop",
        "GetTime",
        "tinsert",
        "wipe",
    },
}

-- Tests run outside the game: busted std, no WoW globals.
files["tests/"] = {
    std = "+busted",
}
