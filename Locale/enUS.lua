local _, ns = ...

-- Default (enUS) strings. Other locales override entries in ruRU.lua.
-- Missing keys fall back to the key itself so a gap is visible, never an error.
ns.L = setmetatable({
    TITLE = "Bagger",
    CAT_QUEST = "Quest",
    CAT_EQUIPMENT = "Equipment",
    CAT_CONSUMABLE = "Consumables",
    CAT_CRAFTING = "Crafting",
    CAT_MISC = "Miscellaneous",
    CAT_JUNK = "Junk",
    FREE_SLOTS = "%d/%d",
    LEGEND = "Categories",
    SPECIALTY_SLOT = "Specialty slot (not counted)",
    GROUPS_BUTTON = "G",
    GROUPS = "Separate groups",
    GROUPS_ON = "on",
    GROUPS_OFF = "off",
    KEYRING_SECTION = "Keyring",
}, {
    __index = function(_, key)
        return key
    end,
})
