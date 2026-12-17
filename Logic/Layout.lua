-- Section grouping and window layout maths.
-- Pure logic: no WoW API calls. See specs/001-combined-bag-categories/data-model.md § Layout and
-- § CategorySection, contracts/modules.md § ns.Layout.
local _, ns = ...

local Layout = {}
ns.Layout = Layout

-- UI units at UI scale 1 (data-model.md § Layout).
Layout.DEFAULTS = {
    cell = 37,
    gap = 2,
    headerHeight = 14,
    padding = 8,
    maxWidth = 1000,
    maxHeight = 620,
}

local D = Layout.DEFAULTS
local MIN_COLUMNS = 8
local MAX_COLUMNS = math.floor((D.maxWidth - 2 * D.padding + D.gap) / (D.cell + D.gap))
-- Worst case: 6 categories + EMPTY, six holding one slot each and one holding the rest.
local WORST_SECTIONS = 7

local function height(headers, rows)
    return 2 * D.padding + headers * D.headerHeight + rows * D.cell + math.max(0, rows - 1) * D.gap
end

-- Smallest column count (8..maxColumns) whose worst-case height fits maxHeight.
function Layout.ColumnsFor(totalSlots)
    local n = math.max(0, totalSlots or 0)
    for columns = MIN_COLUMNS, MAX_COLUMNS do
        local rows = math.min(n, 6) + math.ceil(math.max(0, n - 6) / columns)
        if height(WORST_SECTIONS, rows) <= D.maxHeight then
            return columns
        end
    end
    return MAX_COLUMNS
end

-- Positions are offsets from the window's top-left corner, growing right and down.
function Layout.Compute(sections, opts)
    opts = opts or {}
    local cell = opts.cell or D.cell
    local gap = opts.gap or D.gap
    local headerHeight = opts.headerHeight or D.headerHeight
    local padding = opts.padding or D.padding
    local maxHeight = opts.maxHeight or D.maxHeight

    local total = 0
    for _, section in ipairs(sections) do
        if section.visible ~= false then
            total = total + #section.slots
        end
    end
    local columns = opts.columns or Layout.ColumnsFor(total)

    local positions, headers = {}, {}
    local step = cell + gap
    local y = padding
    local index, usedColumns, shown = 0, 0, 0
    for _, section in ipairs(sections) do
        if section.visible ~= false then
            local count = #section.slots
            if shown > 0 then
                y = y + gap
            end
            shown = shown + 1
            headers[section.key] = { x = padding, y = y }
            y = y + headerHeight
            for i = 1, count do
                local col, row = (i - 1) % columns, math.floor((i - 1) / columns)
                index = index + 1
                positions[index] = { x = padding + col * step, y = y + row * step }
            end
            local rows = math.ceil(count / columns)
            usedColumns = math.max(usedColumns, math.min(count, columns))
            if rows > 0 then
                y = y + rows * step - gap
            end
        end
    end

    local width = 2 * padding + usedColumns * cell + math.max(0, usedColumns - 1) * gap
    local totalHeight = y + padding
    local scale = 1
    if totalHeight > maxHeight then
        scale = maxHeight / totalHeight
    end
    return {
        positions = positions,
        headers = headers,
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
-- Category.order, then EMPTY. A slot is empty when it has no `facts` (data-model.md § BagSlot).
-- EMPTY lists general-purpose slots first, then specialty slots, each in bag order, and is
-- omitted when there are no empty slots. An occupied slot without a known `category` (not yet
-- classified) goes to MISC so nothing is lost.
function Layout.Group(slots)
    local byCategory, general, specialty = {}, {}, {}
    for _, slot in ipairs(slots or {}) do
        if slot.facts then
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
        elseif slot.specialty then
            specialty[#specialty + 1] = slot
        else
            general[#general + 1] = slot
        end
    end

    local sections = {}
    for _, key in ipairs(categoryOrder()) do
        local bucket = byCategory[key]
        if bucket then
            sections[#sections + 1] = { key = key, slots = bucket, visible = true }
        end
    end
    local empty = general
    for _, slot in ipairs(specialty) do
        empty[#empty + 1] = slot
    end
    if #empty > 0 then
        sections[#sections + 1] = { key = "EMPTY", slots = empty, visible = true }
    end
    return sections
end
