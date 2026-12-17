-- luacheck configuration for Bagger (WoW Forever client, Lua 5.1).
std = "lua51"

-- Not our code.
exclude_files = { ".claude/", ".specify/" }

-- Addon code (the repo root is the addon folder): the WoW API is available here and only here.
local addon = {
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

for _, path in ipairs({ "Core.lua", "Compat.lua", "Inventory.lua", "Locale/", "Logic/", "UI/" }) do
    files[path] = addon
end

-- Tests run outside the game: busted std, no WoW globals.
files["tests/"] = {
    std = "+busted",
}
