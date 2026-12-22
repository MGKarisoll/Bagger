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
    SORT = "Sort bags",
    SORT_BUTTON = "S",
    SORT_CANCEL = "Sorting... Click to stop.",
    SORT_STOP_COMBAT = "Sorting is not possible in combat.",
    SORT_STOP_COMBAT_STARTED = "Sorting stopped: combat started.",
    SORT_STOP_CURSOR = "Sorting stopped: an item is on the cursor.",
    SORT_STOP_PLAYER = "Sorting stopped: you moved an item.",
    SORT_STOP_CHANGED = "Sorting stopped: the bag contents changed.",
    SORT_STOP_WINDOW = "Sorting stopped: the bag window was closed.",
    SORT_STOP_INTERACTION = "Sorting stopped: a vendor, bank, mail or trade window changed.",
    SORT_STOP_NOT_READY = "Sorting stopped: item data is still loading. Try again.",
    SORT_STOP_TIMEOUT = "Sorting stopped: the game did not answer in time.",
    SORT_STOP_STUCK = "Sorting stopped: an item could not be moved.",
    SORT_STOP_UNAVAILABLE = "Sorting is not available on this client.",
    BAG_KIND_REAGENT = "Reagent bag",
    BAG_KIND_QUIVER = "Quiver",
    BAG_KIND_AMMO = "Ammo pouch",
    BAG_KIND_SOUL = "Soul bag",
    BAG_KIND_ENCHANTING = "Enchanting bag",
    BAG_KIND_GENERIC = "Specialty bag",
}, {
    __index = function(_, key)
        return key
    end,
})
