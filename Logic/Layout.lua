-- Section grouping and window layout maths.
-- Pure logic: no WoW API calls. See specs/001-combined-bag-categories/data-model.md § Layout and
-- § CategorySection, contracts/modules.md § ns.Layout.
-- Block rule: a section with `block = true` (SPECIALTY_BAG and KEYRING sections) always starts on its
-- own row with groupGap above it, even when groups are not separated; Compute and ColumnsFor account
-- for it.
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

-- The block sizes as a list of positive numbers. `blocks` is nil, a number (one block) or a list;
-- together they never exceed `total` slots.
local function blockSizes(blocks, total)
    local sizes, left = {}, total
    for _, size in ipairs(type(blocks) == "table" and blocks or { blocks }) do
        size = math.min(left, size)
        if size > 0 then
            sizes[#sizes + 1] = size
            left = left - size
        end
    end
    return sizes, total - left
end

-- Smallest column count (8..maxColumns) whose worst-case height fits maxHeight. `blocks` (optional:
-- a number is one block, nil or 0 none, or a list of block sizes) says how many of `totalSlots` sit
-- in each block section (a section that always starts on its own row): the worst case then also
-- counts each block's own rows and one extra group per block, and is never smaller than the case
-- without blocks.
function Layout.ColumnsFor(totalSlots, separateGroups, blocks)
    local n = math.max(0, totalSlots or 0)
    local sizes, blockTotal = blockSizes(blocks, n)
    local other = n - blockTotal
    -- Rows and groups of `count` slots outside the blocks.
    local function worstCase(count, columns)
        if separateGroups then
            local rows = math.min(count, WORST_SECTIONS - 1)
                + math.ceil(math.max(0, count - (WORST_SECTIONS - 1)) / columns)
            return rows, math.min(count, WORST_SECTIONS)
        end
        return math.ceil(count / columns), count > 0 and 1 or 0
    end
    for columns = MIN_COLUMNS, MAX_COLUMNS do
        local worst = height(worstCase(n, columns))
        if #sizes > 0 then
            local rows, groups = worstCase(other, columns)
            for _, size in ipairs(sizes) do
                rows = rows + math.ceil(size / columns)
            end
            worst = math.max(worst, height(rows, groups + #sizes))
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
-- the previous section. A section with `block == true` (SPECIALTY_BAG, KEYRING) always starts on a
-- new row, groupGap below whatever precedes it (nothing if it is the first content), in both modes:
-- the flat grid's last row is closed first. There are no headers (FR-014, FR-017).
function Layout.Compute(sections, opts)
    opts = opts or {}
    local cell = opts.cell or D.cell
    local gap = opts.gap or D.gap
    local groupGap = opts.groupGap or D.groupGap
    local padding = opts.padding or D.padding
    local maxHeight = opts.maxHeight or D.maxHeight
    local separate = opts.separateGroups == true

    local total, blocks = 0, {}
    for _, section in ipairs(sections) do
        if section.visible ~= false then
            total = total + #section.slots
            if section.block == true then
                blocks[#blocks + 1] = #section.slots
            end
        end
    end
    local columns = opts.columns or Layout.ColumnsFor(total, separate, blocks)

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

-- Group slots (input in bag order) into CategorySections: PINNED, one per category that has slots
-- (in Category.order), EMPTY, one SPECIALTY_BAG per specialty bag, KEYRING (006,
-- contracts/specialty-blocks.md § ns.Layout). Every section keeps its slots in input order. A
-- PINNED section leads when a PINNED_ITEMS item is carried (those slots leave every other
-- section). A slot is empty when it has no `facts` (data-model.md § BagSlot).
-- Category sections and EMPTY hold the slots of ordinary bags (`specialty ~= true`) only; EMPTY is
-- omitted when there are no such empty slots. The slots of a specialty bag (`specialty == true`,
-- `keyring ~= true`) form that bag's own block: items, then empty slots, with `bag` and `kind`
-- (the slot's `bagKind`, or GENERIC). Blocks are in the order of each bag's first slot in the
-- input, and a block with no slots left (all pinned) is omitted. Slots with `keyring == true` form
-- the final KEYRING block section: keys, then empty keyring slots; omitted when empty. An occupied
-- ordinary slot without a known `category` (not yet classified) goes to MISC so nothing is lost.
-- `lastBag` (optional, 008 contracts/empty-bag.md § ns.Layout): the empty slots of this ordinary bag
-- come after all others in EMPTY, in input order; no other section depends on it.
function Layout.Group(slots, lastBag)
    local byCategory, general = {}, {}
    local bags, byBag = {}, {}
    local keyKeys, keyEmpty = {}, {}
    local pinned = {}
    local generalLast -- empty slots of `lastBag`, created only when there is one
    for i, id in ipairs(Layout.PINNED_ITEMS) do
        if type(id) == "number" and pinned[id] == nil then
            pinned[id] = { rank = i, slots = {} }
        end
    end
    for _, slot in ipairs(slots or {}) do
        local itemID = slot.facts and slot.facts.itemID
        local pin = type(itemID) == "number" and pinned[itemID]
        local bag
        if slot.specialty == true and not slot.keyring then
            -- Registered before the pin test, so block order follows the bag's first slot.
            local id = slot.bag or false
            bag = byBag[id]
            if not bag then
                bag = { id = slot.bag, kind = slot.bagKind or "GENERIC", items = {}, empty = {} }
                byBag[id] = bag
                bags[#bags + 1] = bag
            end
        end
        if pin then
            -- Pinned: leaves its category section or block; `category` itself is untouched.
            pin.slots[#pin.slots + 1] = slot
        elseif slot.keyring then
            -- Keyring slots go to KEYRING only: keys first, then empty slots.
            local list = slot.facts and keyKeys or keyEmpty
            list[#list + 1] = slot
        elseif bag then
            local list = slot.facts and bag.items or bag.empty
            list[#list + 1] = slot
        elseif slot.facts then
            local key = slot.category
            if ns.Categories and ns.Categories.byKey and not ns.Categories.byKey[key] then
                key = "MISC"
            end
            key = key or "MISC"
            local bucket = byCategory[key]
            if not bucket then
                bucket = {}
                byCategory[key] = bucket
            end
            bucket[#bucket + 1] = slot
        elseif lastBag ~= nil and slot.bag == lastBag then
            generalLast = generalLast or {}
            generalLast[#generalLast + 1] = slot
        else
            general[#general + 1] = slot
        end
    end
    if generalLast then
        for _, slot in ipairs(generalLast) do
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
            sections[#sections + 1] = { key = key, slots = bucket, visible = true }
        end
    end
    if #general > 0 then
        sections[#sections + 1] = { key = "EMPTY", slots = general, visible = true }
    end
    for _, bag in ipairs(bags) do
        local list = bag.items
        for _, slot in ipairs(bag.empty) do
            list[#list + 1] = slot
        end
        if #list > 0 then
            sections[#sections + 1] = {
                key = "SPECIALTY_BAG", bag = bag.id, kind = bag.kind,
                slots = list, visible = true, block = true,
            }
        end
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

-- The `kind` of each visible SPECIALTY_BAG section with slots, in section order; {} when none.
function Layout.BlockKinds(sections)
    local kinds = {}
    for _, section in ipairs(sections or {}) do
        if section.key == "SPECIALTY_BAG" and section.visible ~= false and #section.slots > 0 then
            kinds[#kinds + 1] = section.kind
        end
    end
    return kinds
end
