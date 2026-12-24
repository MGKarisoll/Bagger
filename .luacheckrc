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
        "C_Item",
        "C_Texture",
        "C_Timer",
        "CreateFrame",
        "GetBuildInfo",
        "GetLocale",
        "GetMoney",
        "GetCoinTextureString",
        "GetItemInfo",
        "GetItemInfoInstant",
        "GetItemFamily",
        "GetAtlasInfo",
        "GetFileIDFromPath",
        "ITEM_QUALITY_COLORS",
        "BAG_ITEM_QUALITY_COLORS",
        "PickupContainerItem",
        "CursorHasItem",
        "GetCursorInfo",
        "ClearCursor",
        "GetContainerNumSlots",
        "GetContainerItemInfo",
        "GetContainerItemLink",
        "GetContainerItemQuestInfo",
        "GetContainerItemCooldown",
        "GetContainerNumFreeSlots",
        "GetKeyRingSize",
        "KEYRING_CONTAINER",
        "IsShiftKeyDown",
        "IsControlKeyDown",
        "IsAltKeyDown",
        "IsMetaKeyDown",
        "SpellIsTargeting",
        "SpellCanTargetItem",
        "GetRealmName",
        "UnitName",
        "InCombatLockdown",
        "hooksecurefunc",
        "MoneyFrame_Update",
        "MoneyFrame_SetType",
        "NineSliceUtil",
        "NineSliceLayouts",
        "SetPortraitToTexture",
        "NUM_BAG_SLOTS",
        "NUM_REAGENTBAG_SLOTS",
        "NUM_CONTAINER_FRAMES",
        "UIParent",
        "GameTooltip",
        "CooldownFrame_Set",
        "ContainerFrame_UpdateCooldown",
        "debugprofilestop",
        "GetTime",
        "tinsert",
        "wipe",
    },
}

for _, path in ipairs({ "Core.lua", "Compat.lua", "Inventory.lua", "Sorter.lua", "Locale/", "Logic/", "UI/" }) do
    files[path] = addon
end

-- Tests run outside the game: busted std, no WoW globals.
files["tests/"] = {
    std = "+busted",
}
