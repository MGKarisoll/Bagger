-- Static category definitions and the item-class table.
-- Pure logic: no WoW API calls. See specs/001-combined-bag-categories/data-model.md § Category.
local _, ns = ...

local Categories = {}
ns.Categories = Categories

-- color: research R8 palette (hex converted to 0-1 floats).
local DEFS = {
    { key = "QUEST", precedence = 1, order = 1, color = { r = 0.9490, g = 0.8824, b = 0.2980 } },
    { key = "JUNK", precedence = 2, order = 6, color = { r = 0.6588, g = 0.2353, b = 0.1961 } },
    { key = "EQUIPMENT", precedence = 3, order = 2, color = { r = 0.2353, g = 0.7843, b = 0.7059 } },
    { key = "CONSUMABLE", precedence = 4, order = 3, color = { r = 0.9098, g = 0.3529, b = 0.6118 } },
    { key = "CRAFTING", precedence = 5, order = 4, color = { r = 0.7843, g = 0.5882, b = 0.2941 } },
    { key = "MISC", precedence = 6, order = 5, color = { r = 0.5176, g = 0.5804, b = 0.6902 } },
}

Categories.byKey = {}
Categories.list = {}
for _, def in ipairs(DEFS) do
    def.labelKey = "CAT_" .. def.key
    Categories.byKey[def.key] = def
    Categories.list[#Categories.list + 1] = def
end
table.sort(Categories.list, function(a, b)
    return a.order < b.order
end)

-- classID -> KEY, or { default = KEY, [subclassID] = KEY }. Unlisted classes are MISC.
Categories.classMap = {
    [0] = "CONSUMABLE",
    [1] = "MISC",
    [2] = "EQUIPMENT",
    [3] = "MISC",
    [4] = "EQUIPMENT",
    [5] = "MISC",
    [6] = "EQUIPMENT",
    [7] = "CRAFTING",
    [8] = "MISC",
    [9] = "CRAFTING",
    [10] = "MISC",
    [11] = "MISC",
    [12] = "QUEST",
    [13] = "MISC",
    [14] = "MISC",
    [15] = "MISC",
}

function Categories.Lookup(classID, subclassID)
    if classID == nil then
        return "MISC"
    end
    local entry = Categories.classMap[classID]
    if type(entry) == "table" then
        local override = subclassID ~= nil and entry[subclassID] or nil
        entry = override or entry.default
    end
    if entry and Categories.byKey[entry] then
        return entry
    end
    return "MISC"
end
