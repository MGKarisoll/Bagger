-- Section grouping and window layout maths.
-- Pure logic: no WoW API calls. See specs/001-combined-bag-categories/data-model.md § Layout and
-- § CategorySection, contracts/modules.md § ns.Layout.
-- Block rule: a section with `block = true` (the KEYRING section) always starts on its own row with
-- groupGap above it, even when groups are not separated; Compute and ColumnsFor both account for it.
local _, ns = ...

local Layout = {}
ns.Layout = Layout

-- UI units at UI scale 1 (data-model.md § Layout).
Layout.DEFAULTS = {
    cell = 37,
    gap = 2,
    groupGap = 6,
    padding = 8,
    maxWidth = 1000,
    maxHeight = 620,
}

local D = Layout.DEFAULTS
local MIN_COLUMNS = 8
local MAX_COLUMNS = math.floor((D.maxWidth - 2 * D.padding + D.gap) / (D.cell + D.gap))
-- Worst case when groups are separated: PINNED + 6 categories + EMPTY, seven holding one slot each
-- and one holding the rest.
local WORST_SECTIONS = 8

-- Item IDs shown first in a leading PINNED section (FR-018). Order here is display order.
-- 6948 is the Hearthstone.
Layout.PINNED_ITEMS = { 6948 }

-- data-model.md § Layout: `rows` rows in total, `groups` of them starting a new row.
local function height(rows, groups)
    if rows <= 0 then
        return 2 * D.padding
    end
    return 2 * D.padding + rows * D.cell + (rows - groups) * D.gap + (groups - 1) * D.groupGap
end

-- Smallest column count (8..maxColumns) whose worst-case height fits maxHeight. `blockSlots`
-- (optional, default 0) is how many of `totalSlots` sit in a block section (a section that always
-- starts on its own row): the worst case then also counts those rows and one extra group, and is
-- never smaller than the case without a block.
function Layout.ColumnsFor(totalSlots, separateGroups, blockSlots)
    local n = math.max(0, totalSlots or 0)
    local b = math.min(n, math.max(0, blockSlots or 0))
    local other = n - b
    for columns = MIN_COLUMNS, MAX_COLUMNS do
        local rows, groups
        if separateGroups then
            groups = math.min(n, WORST_SECTIONS)
            rows = math.min(n, WORST_SECTIONS - 1)
                + math.ceil(math.max(0, n - (WORST_SECTIONS - 1)) / columns)
        else
            groups = 1
            rows = math.ceil(n / columns)
        end
        local worst = height(rows, groups)
        if b > 0 then
            local brows, bgroups
            if separateGroups then
                bgroups = math.min(other, WORST_SECTIONS) + 1
                brows = math.min(other, WORST_SECTIONS - 1)
                    + math.ceil(math.max(0, other - (WORST_SECTIONS - 1)) / columns)
            else
                bgroups = other > 0 and 2 or 1
                brows = math.ceil(other / columns)
            end
            brows = brows + math.ceil(b / columns)
            worst = math.max(worst, height(brows, bgroups))
        end
        if worst <= D.maxHeight then
            return columns
        end
    end
    return MAX_COLUMNS
end

-- Positions are offsets from the window's top-left corner, growing right and down.
-- Flat (default): all visible slots flow as one grid, wrapping at `columns`, with no row break or
-- gap between sections. opts.separateGroups: each visible section starts a new row, groupGap below
-- the previous section. A section with `block == true` (KEYRING) always starts on a new row,
-- groupGap below whatever precedes it (nothing if it is the first content), in both modes: the
-- flat grid's last row is closed first. There are no headers (FR-014, FR-017).
function Layout.Compute(sections, opts)
    opts = opts or {}
    local cell = opts.cell or D.cell
    local gap = opts.gap or D.gap
    local groupGap = opts.groupGap or D.groupGap
    local padding = opts.padding or D.padding
    local maxHeight = opts.maxHeight or D.maxHeight
    local separate = opts.separateGroups == true

    local total, blockTotal = 0, 0
    for _, section in ipairs(sections) do
        if section.visible ~= false then
            total = total + #section.slots
            if section.block == true then
                blockTotal = blockTotal + #section.slots
            end
        end
    end
    local columns = opts.columns or Layout.ColumnsFor(total, separate, blockTotal)

    local positions = {}
    local step = cell + gap
    local y = padding
    local index, usedColumns, shown = 0, 0, 0
    local flatCount = 0 -- slots in the current flat run (not yet closed)
    local function closeFlat()
        if flatCount > 0 then
            y = y + math.ceil(flatCount / columns) * step - gap
            usedColumns = math.max(usedColumns, math.min(flatCount, columns))
            flatCount = 0
        end
    end
    for _, section in ipairs(sections) do
        local count = section.visible ~= false and #section.slots or 0
        if count > 0 then
            local own = separate or section.block == true
            if own then
                closeFlat()
                if shown > 0 then
                    y = y + groupGap
                end
            end
            shown = shown + 1
            for i = 1, count do
                -- Flat mode keeps one running index across sections, so rows wrap continuously.
                local n = own and i or (flatCount + i)
                local col, row = (n - 1) % columns, math.floor((n - 1) / columns)
                positions[index + i] = { x = padding + col * step, y = y + row * step }
            end
            index = index + count
            if own then
                y = y + math.ceil(count / columns) * step - gap
                usedColumns = math.max(usedColumns, math.min(count, columns))
            else
                flatCount = flatCount + count
            end
        end
    end
    closeFlat()

    local width = 2 * padding + usedColumns * cell + math.max(0, usedColumns - 1) * gap
    local totalHeight = y + padding
    local scale = 1
    if totalHeight > maxHeight then
        scale = maxHeight / totalHeight
    end
    return {
        positions = positions,
        width = width,
        height = totalHeight,
        scale = scale,
    }
end

-- Display order of category sections. Mirrors ns.Categories.list (Category.order); used only
-- when Categories is not loaded (it loads first per the toc, so this is a fallback).
local FALLBACK_ORDER = { "QUEST", "EQUIPMENT", "CONSUMABLE", "CRAFTING", "MISC", "JUNK" }

local function categoryOrder()
    local keys = {}
    local list = ns.Categories and ns.Categories.list
    for _, source in ipairs(list or FALLBACK_ORDER) do
        keys[#keys + 1] = type(source) == "table" and source.key or source
    end
    return keys
end

-- Group slots (input in bag order) into CategorySections: one per category that has slots, in
-- Category.order, then EMPTY. Inside a category section the slots of general-purpose bags come
-- first, then the slots of specialty bags, each part in bag order (003, research R14), so a
-- specialty bag equipped between two general-purpose bags does not split a group. A PINNED
-- section (in plain bag order) leads when a PINNED_ITEMS item is
-- carried (those slots leave their category section). A slot is empty when it has no `facts` (data-model.md § BagSlot).
-- EMPTY lists general-purpose slots first, then specialty slots, each in bag order, and is
-- omitted when there are no empty slots. Slots with `keyring == true` leave every other section
-- (unless pinned) and form the final KEYRING block section: keys, then empty keyring slots;
-- omitted when empty. An occupied slot without a known `category` (not yet
-- classified) goes to MISC so nothing is lost.
function Layout.Group(slots)
    local byCategory, general, specialty = {}, {}, {}
    local keyKeys, keyEmpty = {}, {}
    local pinned = {}
    for i, id in ipairs(Layout.PINNED_ITEMS) do
        if type(id) == "number" and pinned[id] == nil then
            pinned[id] = { rank = i, slots = {} }
        end
    end
    for _, slot in ipairs(slots or {}) do
        local itemID = slot.facts and slot.facts.itemID
        local pin = type(itemID) == "number" and pinned[itemID]
        if pin then
            -- Pinned: leaves its category section; `category` itself is untouched.
            pin.slots[#pin.slots + 1] = slot
        elseif slot.keyring then
            -- Keyring slots go to KEYRING only: keys first, then empty slots.
            local list = slot.facts and keyKeys or keyEmpty
            list[#list + 1] = slot
        elseif slot.facts then
            local key = slot.category
            if ns.Categories and ns.Categories.byKey and not ns.Categories.byKey[key] then
                key = "MISC"
            end
            key = key or "MISC"
            local bucket = byCategory[key]
            if not bucket then
                bucket = { general = {}, specialty = {} }
                byCategory[key] = bucket
            end
            local part = slot.specialty == true and bucket.specialty or bucket.general
            part[#part + 1] = slot
        elseif slot.specialty then
            specialty[#specialty + 1] = slot
        else
            general[#general + 1] = slot
        end
    end

    local sections = {}
    local ranked = {}
    for _, pin in pairs(pinned) do
        ranked[#ranked + 1] = pin
    end
    table.sort(ranked, function(a, b) return a.rank < b.rank end)
    local pinnedSlots = {}
    for _, pin in ipairs(ranked) do
        for _, slot in ipairs(pin.slots) do
            pinnedSlots[#pinnedSlots + 1] = slot
        end
    end
    if #pinnedSlots > 0 then
        sections[1] = { key = "PINNED", slots = pinnedSlots, visible = true }
    end
    for _, key in ipairs(categoryOrder()) do
        local bucket = byCategory[key]
        if bucket then
            -- General-purpose slots first, then specialty slots.
            local list = bucket.general
            for _, slot in ipairs(bucket.specialty) do
                list[#list + 1] = slot
            end
            sections[#sections + 1] = { key = key, slots = list, visible = true }
        end
    end
    local empty = general
    for _, slot in ipairs(specialty) do
        empty[#empty + 1] = slot
    end
    if #empty > 0 then
        sections[#sections + 1] = { key = "EMPTY", slots = empty, visible = true }
    end
    local keyringSlots = keyKeys
    for _, slot in ipairs(keyEmpty) do
        keyringSlots[#keyringSlots + 1] = slot
    end
    if #keyringSlots > 0 then
        sections[#sections + 1] = { key = "KEYRING", slots = keyringSlots, visible = true, block = true }
    end
    return sections
end
