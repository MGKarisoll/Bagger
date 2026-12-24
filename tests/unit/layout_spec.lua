-- Spec for Logic/Layout.lua (T016; implementation lands in T017).
-- Source of truth: specs/001-combined-bag-categories/data-model.md § Layout and § CategorySection,
-- contracts/modules.md § ns.Layout.
-- Coordinates are offsets from the window's top-left corner, growing right and down.
local load = require("tests.helpers.load").load

describe("ns.Layout", function()
    local ns, L

    before_each(function()
        ns = load("Logic/Layout.lua", {})
        L = ns.Layout
    end)

    -- n general-purpose slots in bag 0, slot 1..n, wrapped in one visible section.
    local function section(key, n, firstSlot)
        local slots = {}
        for i = 1, n do
            slots[i] = { bag = 0, slot = (firstSlot or 1) + i - 1, specialty = false }
        end
        return { key = key, slots = slots, visible = n > 0 }
    end

    -- data-model.md height formula: `rows` rows in total, `groups` of them starting a new row.
    local function expectedHeight(opts, rows, groups)
        return 2 * opts.padding + rows * opts.cell + (rows - groups) * opts.gap
            + (groups - 1) * opts.groupGap
    end

    describe("DEFAULTS", function()
        it("holds the data-model values", function()
            local D = L.DEFAULTS
            assert.are.equal(37, D.cell)
            assert.are.equal(2, D.gap)
            assert.are.equal(6, D.groupGap)
            assert.are.equal(8, D.padding)
            assert.are.equal(1000, D.maxWidth)
            assert.are.equal(620, D.maxHeight)
            assert.is_nil(D.headerHeight)
        end)
    end)

    describe("ColumnsFor", function()
        it("returns 8 for small slot counts, including 0 and 1-6", function()
            for n = 0, 6 do
                assert.are.equal(8, L.ColumnsFor(n), "flat n=" .. n)
                assert.are.equal(8, L.ColumnsFor(n, true), "separated n=" .. n)
            end
        end)

        it("never returns less than 8 or more than 25", function()
            for _, separate in ipairs({ false, true }) do
                for _, n in ipairs({ 0, 1, 16, 36, 72, 108, 144, 180, 220, 500, 5000 }) do
                    local c = L.ColumnsFor(n, separate)
                    assert.is_true(c >= 8 and c <= 25, "n=" .. n .. " c=" .. c)
                end
            end
        end)

        it("returns 12 flat and 25 separated for a full inventory of 180 slots", function()
            assert.are.equal(12, L.ColumnsFor(180))
            assert.are.equal(25, L.ColumnsFor(180, true))
        end)

        it("does not shrink as the slot count grows", function()
            for _, separate in ipairs({ false, true }) do
                local prev = 0
                for n = 0, 260 do
                    local c = L.ColumnsFor(n, separate)
                    assert.is_true(c >= prev, "n=" .. n)
                    prev = c
                end
            end
        end)

        it("picks the smallest count whose worst-case height fits", function()
            local D = L.DEFAULTS
            local function worstHeight(n, columns, separate)
                if separate then
                    -- 8 sections worst case: PINNED + 6 categories + EMPTY (T052).
                    local rows = math.min(n, 7) + math.ceil(math.max(0, n - 7) / columns)
                    return expectedHeight(D, rows, math.min(n, 8))
                end
                return expectedHeight(D, math.ceil(n / columns), 1)
            end
            for _, separate in ipairs({ false, true }) do
                for _, n in ipairs({ 20, 60, 100, 140, 180 }) do
                    local c = L.ColumnsFor(n, separate)
                    assert.is_true(worstHeight(n, c, separate) <= D.maxHeight or c == 25, "fits n=" .. n)
                    if c > 8 then
                        assert.is_true(worstHeight(n, c - 1, separate) > D.maxHeight, "minimal n=" .. n)
                    end
                end
            end
        end)
    end)

    describe("Compute", function()
        it("fits a single 180-slot section at scale 1, flat or separated", function()
            for _, separate in ipairs({ false, true }) do
                local r = L.Compute({ section("MISC", 180) }, { separateGroups = separate })
                assert.is_true(r.width <= 1000)
                assert.is_true(r.height <= 620)
                assert.are.equal(1, r.scale)
            end
        end)

        it("scales down the 220-slot worst case to fit maxHeight (separated)", function()
            local sections = {
                section("QUEST", 1), section("EQUIPMENT", 1), section("CONSUMABLE", 1),
                section("CRAFTING", 1), section("MISC", 1), section("JUNK", 1),
                section("EMPTY", 214),
            }
            local r = L.Compute(sections, { separateGroups = true })
            -- 7 groups, 6 + ceil(214 / 25) = 15 rows at 25 columns.
            assert.are.equal(expectedHeight(L.DEFAULTS, 15, 7), r.height)
            assert.is_true(r.scale < 1)
            assert.is_true(r.height * r.scale <= 620 + 1e-9)
        end)

        it("returns no headers", function()
            local r = L.Compute({ section("QUEST", 2), section("MISC", 2) })
            assert.is_nil(r.headers)
        end)

        it("returns N positions in bag order for a single section", function()
            local n = 30
            local columns = 8
            local r = L.Compute({ section("MISC", n) }, { columns = columns })
            local D = L.DEFAULTS
            local step = D.cell + D.gap
            local count = 0
            for _ in pairs(r.positions) do
                count = count + 1
            end
            assert.are.equal(n, count)
            -- The first slot sits at the top-left padding; there is no header above it.
            assert.are.equal(D.padding, r.positions[1].x)
            assert.are.equal(D.padding, r.positions[1].y)
            for i = 1, n do
                local col, row = (i - 1) % columns, math.floor((i - 1) / columns)
                assert.are.equal(r.positions[1].x + col * step, r.positions[i].x, "x of " .. i)
                assert.are.equal(r.positions[1].y + row * step, r.positions[i].y, "y of " .. i)
            end
        end)

        it("wraps at the default column count when columns is omitted", function()
            local n = 60
            local r = L.Compute({ section("MISC", n) })
            local columns = L.ColumnsFor(n)
            assert.is_true(n > columns)
            assert.are.equal(r.positions[1].x, r.positions[columns + 1].x)
            assert.is_true(r.positions[columns + 1].y > r.positions[columns].y)
            assert.is_true(r.positions[columns].x > r.positions[columns - 1].x)
        end)

        it("covers every position with width and height", function()
            for _, separate in ipairs({ false, true }) do
                for _, n in ipairs({ 1, 7, 8, 9, 36, 180 }) do
                    local r = L.Compute({ section("MISC", n) }, { separateGroups = separate })
                    for i = 1, n do
                        local p = r.positions[i]
                        assert.is_true(p.x >= 0 and p.y >= 0, "origin n=" .. n .. " i=" .. i)
                        assert.is_true(p.x + L.DEFAULTS.cell <= r.width, "width n=" .. n .. " i=" .. i)
                        assert.is_true(p.y + L.DEFAULTS.cell <= r.height, "height n=" .. n .. " i=" .. i)
                    end
                end
            end
        end)

        it("matches the data-model height formula", function()
            local r = L.Compute({ section("MISC", 30) }, { columns = 8 })
            -- Flat: ceil(30 / 8) = 4 rows.
            assert.are.equal(expectedHeight(L.DEFAULTS, 4, 1), r.height)
            local sep = L.Compute({ section("QUEST", 3), section("MISC", 9) }, { columns = 8, separateGroups = true })
            -- 1 + 2 rows, 2 groups.
            assert.are.equal(expectedHeight(L.DEFAULTS, 3, 2), sep.height)
        end)

        describe("flat (default)", function()
            it("flows sections one after another with no row break or gap", function()
                local a, b = section("QUEST", 3), section("MISC", 7, 10)
                local r = L.Compute({ a, b }, { columns = 8 })
                local step = L.DEFAULTS.cell + L.DEFAULTS.gap
                assert.is_nil(r.positions[11])
                -- Slot 4 (first of the second section) directly follows slot 3 in the same row.
                assert.are.equal(r.positions[3].y, r.positions[4].y)
                assert.are.equal(r.positions[3].x + step, r.positions[4].x)
                -- Slot 9 wraps to the next row, in the first column.
                assert.are.equal(r.positions[1].x, r.positions[9].x)
                assert.are.equal(r.positions[1].y + step, r.positions[9].y)
                assert.are.equal(L.DEFAULTS.padding + step + L.DEFAULTS.cell + L.DEFAULTS.padding, r.height)
            end)

            it("gives the same positions as one section holding all the slots", function()
                local sections = { section("QUEST", 5), section("JUNK", 11, 10), section("EMPTY", 4, 30) }
                local r = L.Compute(sections, { columns = 8 })
                local one = L.Compute({ section("MISC", 20) }, { columns = 8 })
                assert.are.same(one.positions, r.positions)
                assert.are.equal(one.height, r.height)
                assert.are.equal(one.width, r.width)
            end)

            it("is the default when separateGroups is false or omitted", function()
                local sections = { section("QUEST", 3), section("MISC", 7, 10) }
                assert.are.same(
                    L.Compute(sections, { columns = 8 }).positions,
                    L.Compute(sections, { columns = 8, separateGroups = false }).positions
                )
            end)

            it("sizes the width by the widest row", function()
                local D = L.DEFAULTS
                local r = L.Compute({ section("QUEST", 3), section("MISC", 2, 10) }, { columns = 8 })
                assert.are.equal(2 * D.padding + 5 * D.cell + 4 * D.gap, r.width)
            end)
        end)

        describe("separated (separateGroups = true)", function()
            it("starts each section on a new row, groupGap below the previous section", function()
                local a, b = section("QUEST", 3), section("MISC", 2, 10)
                local r = L.Compute({ a, b }, { columns = 8, separateGroups = true })
                local D = L.DEFAULTS
                assert.is_not_nil(r.positions[5])
                assert.is_nil(r.positions[6])
                assert.are.equal(r.positions[1].x, r.positions[4].x)
                assert.are.equal(r.positions[1].y + D.cell + D.groupGap, r.positions[4].y)
            end)

            it("starts a wrapped section's next row one cell step down", function()
                local r = L.Compute({ section("QUEST", 10), section("MISC", 1, 20) },
                    { columns = 8, separateGroups = true })
                local D = L.DEFAULTS
                assert.are.equal(r.positions[1].y + D.cell + D.gap, r.positions[9].y)
                assert.are.equal(r.positions[9].y + D.cell + D.groupGap, r.positions[11].y)
            end)
        end)

        it("skips hidden sections", function()
            for _, separate in ipairs({ false, true }) do
                local r = L.Compute({ section("QUEST", 0), section("MISC", 2) },
                    { columns = 8, separateGroups = separate })
                assert.is_not_nil(r.positions[2])
                assert.is_nil(r.positions[3])
                assert.are.equal(L.DEFAULTS.padding, r.positions[1].y)
            end
        end)

        it("returns a valid minimal size for 0 slots", function()
            for _, separate in ipairs({ false, true }) do
                for _, sections in ipairs({ {}, { section("MISC", 0) } }) do
                    local r = L.Compute(sections, { separateGroups = separate })
                    assert.is_nil(next(r.positions))
                    assert.is_true(type(r.width) == "number" and r.width >= 0)
                    assert.are.equal(2 * L.DEFAULTS.padding, r.height)
                    assert.are.equal(1, r.scale)
                end
            end
        end)
    end)

    describe("Group", function()
        local function emptySlot(bag, slot, specialty)
            return { bag = bag, slot = slot, specialty = specialty }
        end

        local function find(sections, key)
            for _, s in ipairs(sections) do
                if s.key == key then
                    return s
                end
            end
        end

        it("puts general-purpose empty slots in EMPTY and each specialty bag's in its block", function()
            local slots = {
                emptySlot(0, 1, false),
                emptySlot(1, 1, true),
                emptySlot(1, 2, true),
                emptySlot(2, 1, false),
                emptySlot(2, 2, false),
                emptySlot(3, 1, true),
            }
            local sections = L.Group(slots)
            local got = {}
            for i, sec in ipairs(sections) do
                local places = {}
                for j, s in ipairs(sec.slots) do
                    places[j] = s.bag .. ":" .. s.slot
                end
                got[i] = { key = sec.key, slots = places }
            end
            assert.are.same({
                { key = "EMPTY", slots = { "0:1", "2:1", "2:2" } },
                { key = "SPECIALTY_BAG", slots = { "1:1", "1:2" } },
                { key = "SPECIALTY_BAG", slots = { "3:1" } },
            }, got)
        end)

        it("keeps EMPTY last", function()
            local sections = L.Group({ emptySlot(0, 1, false) })
            assert.are.equal("EMPTY", sections[#sections].key)
        end)

        it("omits EMPTY when there are no empty slots", function()
            local sections = L.Group({})
            assert.is_nil(find(sections, "EMPTY"))
        end)

        it("puts a specialty-only empty slot in a block, not in EMPTY", function()
            local sections = L.Group({ emptySlot(1, 1, true) })
            assert.is_nil(find(sections, "EMPTY"))
            assert.are.equal(1, #find(sections, "SPECIALTY_BAG").slots)
        end)
    end)

    -- T028: category grouping (final Group, lands in T030). Occupied slots carry `facts` and
    -- `category` (BagSlot.category, set by Inventory via the classifier).
    describe("Group by category", function()
        local ORDER = { "QUEST", "EQUIPMENT", "CONSUMABLE", "CRAFTING", "MISC", "JUNK" }

        local function item(bag, slot, category, specialty)
            return {
                bag = bag, slot = slot, specialty = specialty or false,
                facts = { itemID = 1000 + bag * 100 + slot }, category = category, pending = false,
            }
        end

        local function empty(bag, slot, specialty)
            return { bag = bag, slot = slot, specialty = specialty or false }
        end

        local function keys(sections)
            local out = {}
            for i, s in ipairs(sections) do
                out[i] = s.key
            end
            return out
        end

        local function find(sections, key)
            for _, s in ipairs(sections) do
                if s.key == key then
                    return s
                end
            end
        end

        local function ids(sec)
            local out = {}
            for i, s in ipairs(sec.slots) do
                out[i] = s.bag .. ":" .. s.slot
            end
            return out
        end

        it("orders sections QUEST, EQUIPMENT, CONSUMABLE, CRAFTING, MISC, JUNK, then EMPTY", function()
            -- Input deliberately in a different order from the display order.
            local slots = {
                item(0, 1, "JUNK"), item(0, 2, "MISC"), item(0, 3, "CRAFTING"),
                item(0, 4, "CONSUMABLE"), item(0, 5, "EQUIPMENT"), item(0, 6, "QUEST"),
                empty(0, 7),
            }
            assert.are.same(
                { "QUEST", "EQUIPMENT", "CONSUMABLE", "CRAFTING", "MISC", "JUNK", "EMPTY" },
                keys(L.Group(slots))
            )
        end)

        it("groups each occupied slot under its category", function()
            local slots = { item(0, 1, "MISC"), item(0, 2, "QUEST"), item(0, 3, "MISC") }
            local sections = L.Group(slots)
            assert.are.same({ "0:2" }, ids(find(sections, "QUEST")))
            assert.are.same({ "0:1", "0:3" }, ids(find(sections, "MISC")))
        end)

        it("omits categories that have no slots", function()
            local sections = L.Group({ item(0, 1, "EQUIPMENT"), item(0, 2, "JUNK") })
            assert.are.same({ "EQUIPMENT", "JUNK" }, keys(sections))
        end)

        it("omits every section, EMPTY included, for no slots", function()
            assert.are.same({}, L.Group({}))
        end)

        it("omits EMPTY when no slot is empty, of either kind", function()
            local sections = L.Group({ item(0, 1, "MISC"), item(1, 1, "MISC", true) })
            assert.is_nil(find(sections, "EMPTY"))
        end)

        it("has no EMPTY section when only specialty slots are empty", function()
            local sections = L.Group({ item(0, 1, "MISC"), empty(1, 1, true) })
            assert.are.same({ "MISC", "SPECIALTY_BAG" }, keys(sections))
            assert.are.same({ "1:1" }, ids(find(sections, "SPECIALTY_BAG")))
        end)

        it("marks every returned section visible", function()
            for _, sec in ipairs(L.Group({ item(0, 1, "QUEST"), item(0, 2, "JUNK"), empty(0, 3) })) do
                assert.is_true(sec.visible, sec.key)
            end
        end)

        it("keeps bag order (bag asc, slot asc) inside a section", function()
            local slots = {
                item(0, 1, "CONSUMABLE"), item(0, 2, "MISC"), item(0, 3, "CONSUMABLE"),
                item(1, 1, "CONSUMABLE"), item(1, 2, "CONSUMABLE"), item(2, 1, "CONSUMABLE"),
            }
            assert.are.same(
                { "0:1", "0:3", "1:1", "1:2", "2:1" },
                ids(find(L.Group(slots), "CONSUMABLE"))
            )
        end)

        it("lists only general-purpose slots in EMPTY, specialty slots in their bag's block", function()
            local slots = {
                empty(0, 1), item(0, 2, "MISC"), empty(1, 1, true),
                empty(2, 1), item(2, 2, "QUEST"), empty(3, 1, true),
            }
            local sections = L.Group(slots)
            assert.are.same({ "QUEST", "MISC", "EMPTY", "SPECIALTY_BAG", "SPECIALTY_BAG" }, keys(sections))
            assert.are.same({ "0:1", "2:1" }, ids(find(sections, "EMPTY")))
            assert.are.same({ "1:1" }, ids(sections[4]))
            assert.are.same({ "3:1" }, ids(sections[5]))
            assert.are.same({ "0:2" }, ids(find(sections, "MISC")))
            assert.are.same({ "2:2" }, ids(find(sections, "QUEST")))
        end)

        it("does not put occupied slots into EMPTY or empty slots into a category", function()
            local sections = L.Group({ item(0, 1, "MISC"), empty(0, 2) })
            for _, s in ipairs(find(sections, "EMPTY").slots) do
                assert.is_nil(s.facts)
            end
            for _, s in ipairs(find(sections, "MISC").slots) do
                assert.is_not_nil(s.facts)
            end
        end)

        it("fits the 180-slot worst case (six sections of 1, one of 174) at scale 1, flat or separated", function()
            -- Seven sections: six categories with one item each, 174 empty slots.
            local slots, n = {}, 0
            for _, key in ipairs(ORDER) do
                n = n + 1
                slots[n] = item(0, n, key)
            end
            for _ = 1, 174 do
                n = n + 1
                slots[n] = empty(0, n)
            end
            local sections = L.Group(slots)
            assert.are.equal(7, #sections)
            assert.are.equal(174, #find(sections, "EMPTY").slots)
            for _, separate in ipairs({ false, true }) do
                local r = L.Compute(sections, { separateGroups = separate })
                assert.is_true(r.width <= 1000, "width " .. r.width)
                assert.is_true(r.height <= 620, "height " .. r.height)
                assert.are.equal(1, r.scale)
            end
        end)
    end)

    -- T051: pinned items (FR-018). Written before T052 implements `ns.Layout.PINNED_ITEMS` and the
    -- leading PINNED section, so these specs are expected to fail until then.
    -- Source: data-model.md § Pinned items, contracts/modules.md § ns.Layout.
    describe("pinned items", function()
        local HEARTHSTONE = 6948

        local function item(bag, slot, category, itemID, specialty)
            return {
                bag = bag, slot = slot, specialty = specialty or false,
                facts = { itemID = itemID }, category = category, pending = false,
            }
        end

        local function empty(bag, slot, specialty)
            return { bag = bag, slot = slot, specialty = specialty or false }
        end

        local function find(sections, key)
            for _, s in ipairs(sections) do
                if s.key == key then
                    return s
                end
            end
        end

        local function keys(sections)
            local out = {}
            for i, s in ipairs(sections) do
                out[i] = s.key
            end
            return out
        end

        local function ids(sec)
            local out = {}
            for i, s in ipairs(sec.slots) do
                out[i] = s.bag .. ":" .. s.slot
            end
            return out
        end

        it("lists the Hearthstone (6948) as the initial pinned item", function()
            assert.are.same({ HEARTHSTONE }, L.PINNED_ITEMS)
        end)

        it("puts a carried Hearthstone in a leading PINNED section, not in MISC", function()
            local slots = {
                item(0, 1, "QUEST", 100), item(0, 2, "MISC", HEARTHSTONE), item(0, 3, "MISC", 200),
                empty(0, 4),
            }
            local sections = L.Group(slots)
            assert.are.same({ "PINNED", "QUEST", "MISC", "EMPTY" }, keys(sections))
            assert.are.same({ "0:2" }, ids(find(sections, "PINNED")))
            assert.are.same({ "0:3" }, ids(find(sections, "MISC")))
            assert.is_true(find(sections, "PINNED").visible)
        end)

        it("leaves the pinned slot's category unchanged", function()
            local slot = item(0, 1, "MISC", HEARTHSTONE)
            local pinned = find(L.Group({ slot }), "PINNED")
            assert.are.equal(slot, pinned.slots[1])
            assert.are.equal("MISC", pinned.slots[1].category)
        end)

        it("shows each slot once, with no MISC section left over for a lone Hearthstone", function()
            local sections = L.Group({ item(0, 1, "MISC", HEARTHSTONE) })
            assert.are.same({ "PINNED" }, keys(sections))
        end)

        it("keeps several copies of a pinned item in bag order", function()
            local slots = {
                item(2, 3, "MISC", HEARTHSTONE), item(0, 5, "MISC", 200),
                item(0, 2, "MISC", HEARTHSTONE), item(1, 1, "MISC", HEARTHSTONE),
            }
            -- The input is in bag order already; Group must not reorder within the section.
            table.sort(slots, function(a, b)
                if a.bag ~= b.bag then
                    return a.bag < b.bag
                end
                return a.slot < b.slot
            end)
            assert.are.same({ "0:2", "1:1", "2:3" }, ids(find(L.Group(slots), "PINNED")))
        end)

        it("orders two pinned IDs by list position, then bag order", function()
            L.PINNED_ITEMS = { 5000, HEARTHSTONE }
            local slots = {
                item(0, 1, "MISC", HEARTHSTONE), item(0, 2, "MISC", 5000),
                item(0, 3, "MISC", HEARTHSTONE), item(1, 1, "EQUIPMENT", 5000),
            }
            assert.are.same({ "0:2", "1:1", "0:1", "0:3" }, ids(find(L.Group(slots), "PINNED")))
        end)

        it("has no PINNED section when no pinned item is carried", function()
            local sections = L.Group({ item(0, 1, "MISC", 200), empty(0, 2) })
            assert.is_nil(find(sections, "PINNED"))
            assert.are.same({ "MISC", "EMPTY" }, keys(sections))
        end)

        it("never pins an empty slot", function()
            local slot = empty(0, 1)
            slot.itemID = HEARTHSTONE
            local sections = L.Group({ slot })
            assert.is_nil(find(sections, "PINNED"))
            assert.are.same({ "EMPTY" }, keys(sections))
        end)

        it("pins a pending slot (class unknown) by its itemID", function()
            local slot = {
                bag = 0, slot = 1, specialty = false,
                facts = { itemID = HEARTHSTONE }, pending = true, -- no classID, no category yet
            }
            local sections = L.Group({ slot, item(0, 2, "MISC", 200) })
            assert.are.same({ "PINNED", "MISC" }, keys(sections))
            assert.are.same({ "0:1" }, ids(find(sections, "PINNED")))
        end)

        it("matches by number only, never by another ID, a name or a numeric string", function()
            local slots = {
                item(0, 1, "MISC", 6949),
                item(0, 2, "MISC", "6948"),
                { bag = 0, slot = 3, specialty = false, category = "MISC", pending = false,
                    facts = { itemID = 1, name = "Hearthstone" } },
                { bag = 0, slot = 4, specialty = false, category = "MISC", pending = false,
                    facts = { name = "6948" } },
                { bag = 0, slot = 5, specialty = false, category = "MISC", pending = false,
                    facts = { itemID = { 6948 } } },
            }
            local sections = L.Group(slots)
            assert.is_nil(find(sections, "PINNED"))
            assert.are.equal(5, #find(sections, "MISC").slots)
        end)

        it("pins a Hearthstone in a specialty bag or the keyring too", function()
            local slots = {
                item(0, 1, "MISC", 200), item(1, 1, "MISC", HEARTHSTONE, true),
                item(-1, 1, "MISC", HEARTHSTONE, true),
            }
            assert.are.same({ "1:1", "-1:1" }, ids(find(L.Group(slots), "PINNED")))
        end)

        describe("with Compute", function()
            local function pinnedSections(copies)
                local slots = {}
                for i = 1, copies do
                    slots[#slots + 1] = item(0, i, "MISC", HEARTHSTONE)
                end
                slots[#slots + 1] = item(0, 10, "QUEST", 100)
                slots[#slots + 1] = item(0, 11, "MISC", 200)
                return L.Group(slots)
            end

            it("flat: puts the Hearthstone at position 1, followed by the first group", function()
                local sections = pinnedSections(1)
                assert.are.equal(HEARTHSTONE, sections[1].slots[1].facts.itemID)
                local r = L.Compute(sections, { columns = 8 })
                local D = L.DEFAULTS
                local step = D.cell + D.gap
                assert.are.same({ x = D.padding, y = D.padding }, r.positions[1])
                -- The next group follows in the same row with no break or gap.
                assert.are.same({ x = D.padding + step, y = D.padding }, r.positions[2])
                assert.are.same({ x = D.padding + 2 * step, y = D.padding }, r.positions[3])
            end)

            it("separated: the pinned group starts its own first row with no gap above", function()
                local sections = pinnedSections(1)
                local r = L.Compute(sections, { columns = 8, separateGroups = true })
                local D = L.DEFAULTS
                assert.are.same({ x = D.padding, y = D.padding }, r.positions[1])
                -- The next group is groupGap below the pinned row, in the first column.
                assert.are.same({ x = D.padding, y = D.padding + D.cell + D.groupGap }, r.positions[2])
                assert.are.equal(expectedHeight(D, 3, 3), r.height)
            end)

            it("separated: a wrapped pinned group still starts at the top", function()
                local sections = pinnedSections(10)
                local r = L.Compute(sections, { columns = 8, separateGroups = true })
                local D = L.DEFAULTS
                assert.are.equal(D.padding, r.positions[1].y)
                assert.are.equal(D.padding + D.cell + D.gap, r.positions[9].y)
                assert.are.equal(r.positions[9].y + D.cell + D.groupGap, r.positions[11].y)
            end)
        end)

        it("fits the 180-slot worst case with a PINNED section (8 sections) at scale 1", function()
            local ORDER = { "QUEST", "EQUIPMENT", "CONSUMABLE", "CRAFTING", "MISC", "JUNK" }
            -- Hearthstone, one item in each of the six categories, 172 empty slots.
            local slots, n = { item(0, 1, "MISC", HEARTHSTONE) }, 1
            for i, key in ipairs(ORDER) do
                n = n + 1
                slots[n] = item(0, n, key, 100 + i)
            end
            for _ = 1, 172 do
                n = n + 1
                slots[n] = empty(0, n)
            end
            local sections = L.Group(slots)
            assert.are.equal(8, #sections)
            assert.are.equal("PINNED", sections[1].key)
            assert.are.equal("EMPTY", sections[8].key)
            for _, separate in ipairs({ false, true }) do
                local r = L.Compute(sections, { separateGroups = separate })
                assert.is_true(r.width <= 1000, "width " .. r.width)
                assert.is_true(r.height <= 620, "height " .. r.height)
                assert.are.equal(1, r.scale)
            end
        end)
    end)

    -- 002 T002: keyring as a separate, final KEYRING block section.
    -- Source: specs/002-keyring-separate-section/data-model.md and contracts/layout-and-legend.md.
    -- Slots carry BagSlot.keyring (set by Inventory since T001); Layout.Group lands in T004.
    describe("Group keyring section (002)", function()
        -- enabled by T004: set to true when Layout.Group builds KEYRING (un-pends every case below).
        local T004_DONE = true
        local case = T004_DONE and it or pending

        local function item(bag, slot, itemID, keyring)
            return {
                bag = bag, slot = slot, specialty = keyring or false, keyring = keyring or false,
                facts = { itemID = itemID }, category = "MISC", pending = false,
            }
        end

        local function empty(bag, slot, keyring, specialty)
            return {
                bag = bag, slot = slot, specialty = keyring or specialty or false,
                keyring = keyring or false,
            }
        end

        local function keys(sections)
            local out = {}
            for i, s in ipairs(sections) do
                out[i] = s.key
            end
            return out
        end

        local function find(sections, key)
            for _, s in ipairs(sections) do
                if s.key == key then
                    return s
                end
            end
        end

        local function ids(sec)
            local out = {}
            for i, s in ipairs(sec.slots) do
                out[i] = s.bag .. ":" .. s.slot
            end
            return out
        end

        case("puts keyring slots only in a final KEYRING block section", function()
            local sections = L.Group({
                item(0, 1, 100), empty(0, 2),
                item(-2, 1, 9001, true), empty(-2, 2, true),
            })
            assert.are.same({ "MISC", "EMPTY", "KEYRING" }, keys(sections))
            local k = find(sections, "KEYRING")
            assert.is_true(k.block)
            assert.is_true(k.visible)
        end)

        case("lists keys before empty keyring slots, after EMPTY", function()
            local sections = L.Group({
                empty(-2, 1, true), item(-2, 2, 9001, true),
                empty(-2, 3, true), item(-2, 4, 9002, true),
                empty(0, 1),
            })
            assert.are.equal("KEYRING", sections[#sections].key)
            assert.are.equal("EMPTY", sections[#sections - 1].key)
            assert.are.same({ "-2:2", "-2:4", "-2:1", "-2:3" }, ids(find(sections, "KEYRING")))
        end)

        case("keeps keyring slots out of EMPTY and the category sections", function()
            local sections = L.Group({
                item(0, 1, 100), empty(0, 2), empty(1, 1, false, true),
                item(-2, 1, 9001, true), empty(-2, 2, true),
            })
            assert.are.same({ "MISC", "EMPTY", "SPECIALTY_BAG", "KEYRING" }, keys(sections))
            assert.are.same({ "0:2" }, ids(find(sections, "EMPTY")))
            assert.are.same({ "1:1" }, ids(find(sections, "SPECIALTY_BAG")))
            assert.are.same({ "0:1" }, ids(find(sections, "MISC")))
        end)

        case("emits no KEYRING section without keyring slots", function()
            local sections = L.Group({ item(0, 1, 100), empty(0, 2), empty(1, 1, false, true) })
            assert.is_nil(find(sections, "KEYRING"))
            assert.is_nil(find(L.Group({}), "KEYRING"))
        end)

        case("emits KEYRING alone when the keyring is the only content", function()
            local sections = L.Group({ empty(-2, 1, true) })
            assert.are.same({ "KEYRING" }, keys(sections))
        end)

        case("leaves a pinned item from the keyring in PINNED only", function()
            local sections = L.Group({
                item(0, 1, 100), item(-2, 1, 6948, true), item(-2, 2, 9001, true),
            })
            assert.are.same({ "PINNED", "MISC", "KEYRING" }, keys(sections))
            assert.are.same({ "-2:1" }, ids(find(sections, "PINNED")))
            assert.are.same({ "-2:2" }, ids(find(sections, "KEYRING")))
        end)

        case("omits KEYRING when its only item is pinned", function()
            local sections = L.Group({ item(-2, 1, 6948, true) })
            assert.are.same({ "PINNED" }, keys(sections))
        end)
    end)

    -- 002 T003: block sections (the KEYRING section) in Layout.Compute / Layout.ColumnsFor.
    -- Source: specs/002-keyring-separate-section/contracts/layout-and-legend.md.
    describe("block sections (002)", function()
        local T005_DONE = true
        local case = T005_DONE and it or pending

        local D
        before_each(function()
            D = L.DEFAULTS
        end)

        local function block(n, firstSlot)
            local sec = section("KEYRING", n, firstSlot or 100)
            sec.block = true
            return sec
        end

        local function both(fn)
            for _, separate in ipairs({ false, true }) do
                fn(separate, "separate=" .. tostring(separate))
            end
        end

        case("starts the block on a new row with groupGap above it, in flat and separate mode", function()
            both(function(separate, msg)
                local r = L.Compute({ section("QUEST", 3), block(2) },
                    { columns = 8, separateGroups = separate })
                assert.are.equal(D.padding, r.positions[4].x, msg)
                assert.are.equal(D.padding + D.cell + D.groupGap, r.positions[4].y, msg)
                assert.are.equal(D.padding + D.cell + D.groupGap, r.positions[5].y, msg)
                assert.are.equal(r.positions[4].x + D.cell + D.gap, r.positions[5].x, msg)
            end)
        end)

        case("closes the flat grid's last row first, even when it is full or wrapped", function()
            local r = L.Compute({ section("QUEST", 10), block(1) }, { columns = 8 })
            -- 10 slots take two rows; the block sits groupGap below the second row.
            assert.are.equal(D.padding + 2 * D.cell + D.gap + D.groupGap, r.positions[11].y)
            assert.are.equal(D.padding, r.positions[11].x)
        end)

        case("keeps the block's internal offsets identical in flat and separate mode", function()
            local function offsets(separate)
                local r = L.Compute({ section("QUEST", 3), section("MISC", 6, 10), block(11) },
                    { columns = 8, separateGroups = separate })
                local first, out = r.positions[10], {}
                for i = 10, 20 do
                    out[#out + 1] = { x = r.positions[i].x - first.x, y = r.positions[i].y - first.y }
                end
                return out, first.x
            end
            local flat, flatX = offsets(false)
            local sep, sepX = offsets(true)
            assert.are.same(flat, sep)
            assert.are.equal(D.padding, flatX)
            assert.are.equal(D.padding, sepX)
        end)

        case("wraps a long block at the column count from column 1", function()
            both(function(separate, msg)
                local r = L.Compute({ section("QUEST", 2), block(10) },
                    { columns = 8, separateGroups = separate })
                assert.are.equal(D.padding, r.positions[3].x, msg)
                assert.are.equal(D.padding, r.positions[11].x, msg)
                assert.are.equal(r.positions[3].y + D.cell + D.gap, r.positions[11].y, msg)
            end)
        end)

        case("does not pad the block to a full row: the height ends with its last row", function()
            both(function(separate, msg)
                -- 9 slots (2 rows at 8 columns) + 3 block slots (1 row): 3 rows, 2 groups.
                local r = L.Compute({ section("QUEST", 9), block(3) },
                    { columns = 8, separateGroups = separate })
                assert.are.equal(expectedHeight(D, 3, 2), r.height, msg)
                assert.is_nil(r.positions[13], msg)
            end)
        end)

        case("adds no gap when the block is the first visible content", function()
            both(function(separate, msg)
                for _, sections in ipairs({ { block(3) }, { section("QUEST", 0), block(3) } }) do
                    local r = L.Compute(sections, { columns = 8, separateGroups = separate })
                    assert.are.same({ x = D.padding, y = D.padding }, r.positions[1], msg)
                    assert.are.equal(expectedHeight(D, 1, 1), r.height, msg)
                end
            end)
        end)

        case("makes the width cover the block", function()
            both(function(separate, msg)
                local r = L.Compute({ section("QUEST", 3), block(8) },
                    { columns = 8, separateGroups = separate })
                assert.are.equal(2 * D.padding + 8 * D.cell + 7 * D.gap, r.width, msg)
                local narrow = L.Compute({ section("QUEST", 3), block(2) },
                    { columns = 8, separateGroups = separate })
                assert.are.equal(2 * D.padding + 3 * D.cell + 2 * D.gap, narrow.width, msg)
            end)
        end)

        case("sizes the columns from ColumnsFor with the block size when columns is not given", function()
            both(function(separate, msg)
                local cols = L.ColumnsFor(25, separate, 20)
                local r = L.Compute({ section("QUEST", 5), block(20) }, { separateGroups = separate })
                local used = math.min(20, cols)
                assert.are.equal(2 * D.padding + used * D.cell + (used - 1) * D.gap, r.width, msg)
            end)
        end)

        it("lays out a section without block exactly as before", function()
            both(function(separate, msg)
                local a, b = section("QUEST", 3), section("MISC", 7, 10)
                b.block = false
                assert.are.same(
                    L.Compute({ section("QUEST", 3), section("MISC", 7, 10) },
                        { columns = 8, separateGroups = separate }),
                    L.Compute({ a, b }, { columns = 8, separateGroups = separate }), msg)
            end)
        end)

        describe("ColumnsFor with blockSlots", function()
            it("equals the 001 result when blockSlots is 0 or omitted", function()
                both(function(separate, msg)
                    for _, n in ipairs({ 0, 1, 16, 60, 100, 180, 220, 500 }) do
                        local base = L.ColumnsFor(n, separate)
                        assert.are.equal(base, L.ColumnsFor(n, separate, 0), msg .. " n=" .. n)
                        assert.are.equal(base, L.ColumnsFor(n, separate, nil), msg .. " n=" .. n)
                    end
                end)
            end)

            case("includes the block's rows and extra group (flat: smallest columns that fit)", function()
                local function worstHeight(n, b, columns)
                    return expectedHeight(D, math.ceil((n - b) / columns) + math.ceil(b / columns),
                        b > 0 and 2 or 1)
                end
                for _, n in ipairs({ 40, 100, 150, 180 }) do
                    for _, b in ipairs({ 1, 4, 20 }) do
                        local c = L.ColumnsFor(n, false, b)
                        assert.is_true(worstHeight(n, b, c) <= D.maxHeight or c == 25, "fits n=" .. n)
                        if c > 8 then
                            assert.is_true(worstHeight(n, b, c - 1) > D.maxHeight, "minimal n=" .. n)
                        end
                    end
                end
            end)

            case("never needs fewer columns than without a block and stays within 8..25", function()
                both(function(separate, msg)
                    for _, n in ipairs({ 20, 60, 100, 140, 180, 220 }) do
                        for _, b in ipairs({ 1, 4, 16 }) do
                            local c = L.ColumnsFor(n, separate, b)
                            assert.is_true(c >= L.ColumnsFor(n, separate), msg .. " n=" .. n .. " b=" .. b)
                            assert.is_true(c >= 8 and c <= 25, msg .. " n=" .. n .. " b=" .. b)
                        end
                    end
                end)
            end)
        end)
    end)

    -- 002 T011: without keyring slots the layout is exactly the 001 result (US3). Expected values
    -- are written by hand from data-model.md (cell 37, gap 2, groupGap 6, padding 8), not derived.
    describe("no keyring slots: 001 regression (002)", function()
        local function slot(bag, n, category, keyring)
            return {
                bag = bag, slot = n, specialty = false, keyring = keyring,
                facts = { itemID = 5000 + bag * 100 + n }, category = category, pending = false,
            }
        end

        local function inventory(keyringField)
            return {
                slot(0, 1, "QUEST", keyringField), slot(0, 2, "MISC", keyringField),
                { bag = 0, slot = 3, specialty = false, keyring = keyringField },
                { bag = 1, slot = 1, specialty = false, keyring = keyringField },
            }
        end

        local function shape(sections)
            local out = {}
            for i, sec in ipairs(sections) do
                local ids = {}
                for j, s in ipairs(sec.slots) do
                    ids[j] = s.bag .. ":" .. s.slot
                end
                out[i] = { key = sec.key, visible = sec.visible, block = sec.block, slots = ids }
            end
            return out
        end

        it("Group yields only the 001 sections, none a block, whether keyring is nil or false", function()
            local expected = {
                { key = "QUEST", visible = true, slots = { "0:1" } },
                { key = "MISC", visible = true, slots = { "0:2" } },
                { key = "EMPTY", visible = true, slots = { "0:3", "1:1" } },
            }
            assert.are.same(expected, shape(L.Group(inventory(nil))))
            assert.are.same(expected, shape(L.Group(inventory(false))))
        end)

        it("Group of an empty inventory is empty", function()
            assert.are.same({}, L.Group({}))
        end)

        it("Compute flat: one continuous grid, no row break between sections", function()
            local r = L.Compute({ section("QUEST", 3), section("MISC", 7, 10) }, { columns = 8 })
            assert.are.same({ x = 8, y = 8 }, r.positions[1])
            assert.are.same({ x = 86, y = 8 }, r.positions[3])
            assert.are.same({ x = 8 + 5 * 39, y = 8 }, r.positions[6])
            assert.are.same({ x = 8 + 7 * 39, y = 8 }, r.positions[8])
            assert.are.same({ x = 8, y = 47 }, r.positions[9])
            assert.are.same({ x = 47, y = 47 }, r.positions[10])
            assert.are.equal(326, r.width)
            assert.are.equal(92, r.height)
            assert.are.equal(1, r.scale)
        end)

        it("Compute separated: each section on its own row, groupGap between", function()
            local r = L.Compute({ section("QUEST", 3), section("MISC", 7, 10) },
                { columns = 8, separateGroups = true })
            assert.are.same({ x = 8, y = 8 }, r.positions[1])
            assert.are.same({ x = 86, y = 8 }, r.positions[3])
            assert.are.same({ x = 8, y = 51 }, r.positions[4])
            assert.are.same({ x = 8 + 6 * 39, y = 51 }, r.positions[10])
            assert.are.equal(287, r.width)
            assert.are.equal(96, r.height)
        end)

        it("Compute without columns picks the 001 count (8 for 10 slots)", function()
            for _, separate in ipairs({ false, true }) do
                local given = L.Compute({ section("QUEST", 3), section("MISC", 7, 10) },
                    { columns = 8, separateGroups = separate })
                local derived = L.Compute({ section("QUEST", 3), section("MISC", 7, 10) },
                    { separateGroups = separate })
                assert.are.same(given, derived)
            end
        end)

        it("ColumnsFor keeps the 001 values with blockSlots 0 or nil", function()
            for _, b in ipairs({ 0, false }) do
                local block = b or nil
                for n = 0, 6 do
                    assert.are.equal(8, L.ColumnsFor(n, false, block))
                    assert.are.equal(8, L.ColumnsFor(n, true, block))
                end
                assert.are.equal(8, L.ColumnsFor(100, false, block))
                assert.are.equal(10, L.ColumnsFor(140, false, block))
                assert.are.equal(12, L.ColumnsFor(180, false, block))
                assert.are.equal(25, L.ColumnsFor(180, true, block))
            end
        end)
    end)

    -- 003 put specialty-bag slots after the general ones inside a section (research R14). 006 gives
    -- every specialty bag its own block instead (contracts/specialty-blocks.md § ns.Layout).
    describe("Group: specialty-bag slots (003, amended by 006)", function()
        local function item(bag, slot, category, specialty, itemID)
            return {
                bag = bag, slot = slot, specialty = specialty or false, keyring = false,
                facts = { itemID = itemID or (1000 + bag * 100 + slot) }, category = category,
            }
        end

        local function empty(bag, slot, specialty)
            return { bag = bag, slot = slot, specialty = specialty or false, keyring = false }
        end

        local function find(sections, key)
            for _, s in ipairs(sections) do
                if s.key == key then
                    return s
                end
            end
        end

        local function keys(sections)
            local out = {}
            for i, s in ipairs(sections) do
                out[i] = s.key
            end
            return out
        end

        -- "bag:slot" of every slot of a section, in order.
        local function places(sec)
            local out = {}
            for i, s in ipairs(sec.slots) do
                out[i] = s.bag .. ":" .. s.slot
            end
            return out
        end

        it("gives a specialty bag between two bags its own block, without splitting the groups", function()
            local slots = {
                item(0, 1, "CRAFTING"), item(0, 2, "QUEST"),
                item(1, 1, "CRAFTING", true), item(1, 2, "CRAFTING", true),
                item(2, 1, "CRAFTING"), item(2, 2, "QUEST"), item(2, 3, "CRAFTING"),
            }
            local sections = L.Group(slots)
            assert.same({ "QUEST", "CRAFTING", "SPECIALTY_BAG" }, keys(sections))
            assert.same({ "0:1", "2:1", "2:3" }, places(find(sections, "CRAFTING")))
            assert.same({ "0:2", "2:2" }, places(find(sections, "QUEST")))
            assert.same({ "1:1", "1:2" }, places(find(sections, "SPECIALTY_BAG")))
        end)

        it("orders several blocks by the bag's first slot, each in input order", function()
            local slots = {
                item(1, 1, "MISC", true), item(0, 1, "MISC"), item(3, 2, "MISC", true),
                item(2, 4, "MISC"), item(3, 1, "MISC", true), item(4, 1, "MISC"),
            }
            local sections = L.Group(slots)
            assert.same({ "MISC", "SPECIALTY_BAG", "SPECIALTY_BAG" }, keys(sections))
            assert.same({ "0:1", "2:4", "4:1" }, places(sections[1]))
            assert.same({ "1:1" }, places(sections[2]))
            assert.same({ "3:2", "3:1" }, places(sections[3]))
        end)

        it("takes specialty slots of every category, or none, out of the category sections", function()
            local slots = {
                item(1, 1, "JUNK", true), item(1, 2, nil, true), item(1, 3, "EQUIPMENT", true),
                item(2, 1, "EQUIPMENT"), item(2, 2, "JUNK"), item(2, 3, "MISC"),
            }
            local sections = L.Group(slots)
            assert.same({ "2:1" }, places(find(sections, "EQUIPMENT")))
            assert.same({ "2:2" }, places(find(sections, "JUNK")))
            assert.same({ "2:3" }, places(find(sections, "MISC")))
            assert.same({ "1:1", "1:2", "1:3" }, places(find(sections, "SPECIALTY_BAG")))
        end)

        it("leaves PINNED and KEYRING unchanged, with the blocks between EMPTY and KEYRING", function()
            local key = item(-1, 1, "MISC", true, 9)
            key.keyring = true
            local keyEmpty = empty(-1, 2, true)
            keyEmpty.keyring = true
            local slots = {
                item(1, 1, "MISC", true, 6948), item(0, 1, "JUNK"), empty(1, 2, true), empty(0, 2),
                item(2, 1, "MISC", false, 6948), item(1, 3, "QUEST", true), empty(2, 2),
                key, keyEmpty,
            }
            local sections = L.Group(slots)
            assert.same({ "PINNED", "JUNK", "EMPTY", "SPECIALTY_BAG", "KEYRING" }, keys(sections))
            assert.same({ "1:1", "2:1" }, places(find(sections, "PINNED")))
            assert.same({ "0:2", "2:2" }, places(find(sections, "EMPTY")))
            assert.same({ "1:3", "1:2" }, places(find(sections, "SPECIALTY_BAG")))
            assert.same({ "-1:1", "-1:2" }, places(find(sections, "KEYRING")))
            assert.is_true(find(sections, "KEYRING").block)
        end)

        it("with no specialty bag the result is plain bag order, as before (FR-007d)", function()
            local slots = {
                item(0, 1, "MISC"), item(0, 2, "QUEST"), item(1, 1, "MISC"), empty(1, 2),
                item(2, 1, "QUEST"), item(2, 2, "MISC"),
            }
            local sections = L.Group(slots)
            assert.same({ "QUEST", "MISC", "EMPTY" }, keys(sections))
            assert.same({ "0:1", "1:1", "2:2" }, places(find(sections, "MISC")))
            assert.same({ "0:2", "2:1" }, places(find(sections, "QUEST")))
        end)

        it("with the specialty bag last, its slots form a block after EMPTY", function()
            local slots = {
                item(0, 1, "CRAFTING"), item(1, 1, "CRAFTING"), item(1, 2, "QUEST"),
                item(4, 1, "CRAFTING", true), item(4, 2, "QUEST", true), empty(4, 3, true),
            }
            local sections = L.Group(slots)
            assert.same({ "QUEST", "CRAFTING", "SPECIALTY_BAG" }, keys(sections))
            assert.same({ "0:1", "1:1" }, places(find(sections, "CRAFTING")))
            assert.same({ "1:2" }, places(find(sections, "QUEST")))
            assert.same({ "4:1", "4:2", "4:3" }, places(find(sections, "SPECIALTY_BAG")))
        end)

        it("keeps every slot exactly once", function()
            local slots = {
                item(1, 1, "MISC", true), item(0, 1, "MISC"), empty(1, 2, true), item(2, 1, "JUNK"),
                item(1, 3, "JUNK", true), empty(0, 2),
            }
            local seen, n = {}, 0
            for _, sec in ipairs(L.Group(slots)) do
                for _, s in ipairs(sec.slots) do
                    assert.is_nil(seen[s])
                    seen[s] = true
                    n = n + 1
                end
            end
            assert.equal(#slots, n)
        end)
    end)
    -- 006 T007: one SPECIALTY_BAG block per specialty bag, and BlockKinds.
    -- Source: specs/006-separate-specialty-bags/data-model.md § CategorySection,
    -- contracts/specialty-blocks.md § ns.Layout, quickstart.md §1.
    describe("Group specialty-bag blocks (006)", function()
        local REAGENT_BAG = 5

        local function item(bag, slot, category, itemID)
            return {
                bag = bag, slot = slot, specialty = false, keyring = false,
                facts = { itemID = itemID or (1000 + bag * 100 + slot) }, category = category,
                pending = false,
            }
        end

        local function empty(bag, slot)
            return { bag = bag, slot = slot, specialty = false, keyring = false }
        end

        local function reagent(rec)
            rec.specialty, rec.reagentBag, rec.bagKind = true, true, "REAGENT"
            return rec
        end

        local function keyring(rec)
            rec.specialty, rec.keyring = true, true
            return rec
        end

        local function find(sections, key)
            for _, s in ipairs(sections) do
                if s.key == key then
                    return s
                end
            end
        end

        local function keys(sections)
            local out = {}
            for i, s in ipairs(sections) do
                out[i] = s.key
            end
            return out
        end

        local function places(sec)
            local out = {}
            for i, s in ipairs(sec.slots) do
                out[i] = s.bag .. ":" .. s.slot
            end
            return out
        end

        -- An ordinary bag, a reagent bag with items and empties mixed, and the keyring.
        local function inventory()
            return {
                item(0, 1, "MISC"), empty(0, 2),
                reagent(empty(REAGENT_BAG, 1)), reagent(item(REAGENT_BAG, 2, "CRAFTING")),
                reagent(empty(REAGENT_BAG, 3)), reagent(item(REAGENT_BAG, 4, "JUNK")),
                keyring(item(-2, 1, "MISC")), keyring(empty(-2, 2)),
            }
        end

        it("gives one block, items then empties, after EMPTY and before KEYRING", function()
            local sections = L.Group(inventory())
            assert.are.same({ "MISC", "EMPTY", "SPECIALTY_BAG", "KEYRING" }, keys(sections))
            local b = find(sections, "SPECIALTY_BAG")
            assert.are.equal(REAGENT_BAG, b.bag)
            assert.are.equal("REAGENT", b.kind)
            assert.is_true(b.block)
            assert.is_true(b.visible)
            assert.are.same({ "5:2", "5:4", "5:1", "5:3" }, places(b))
        end)

        it("puts no slot of the bag into a category section or EMPTY", function()
            local sections = L.Group(inventory())
            assert.are.same({ "0:1" }, places(find(sections, "MISC")))
            assert.are.same({ "0:2" }, places(find(sections, "EMPTY")))
            assert.is_nil(find(sections, "CRAFTING"))
            assert.is_nil(find(sections, "JUNK"))
        end)

        it("keeps every occupied slot exactly once", function()
            local slots = inventory()
            local seen = {}
            for _, sec in ipairs(L.Group(slots)) do
                for _, s in ipairs(sec.slots) do
                    seen[s] = (seen[s] or 0) + 1
                end
            end
            for _, s in ipairs(slots) do
                if s.facts then
                    assert.are.equal(1, seen[s], s.bag .. ":" .. s.slot)
                end
            end
        end)

        it("puts a pinned Hearthstone in a specialty bag only in PINNED", function()
            local sections = L.Group({
                item(0, 1, "MISC"), reagent(item(REAGENT_BAG, 1, "MISC", 6948)),
                reagent(item(REAGENT_BAG, 2, "CRAFTING")),
            })
            assert.are.same({ "PINNED", "MISC", "SPECIALTY_BAG" }, keys(sections))
            assert.are.same({ "5:1" }, places(find(sections, "PINNED")))
            assert.are.same({ "5:2" }, places(find(sections, "SPECIALTY_BAG")))
        end)

        it("gives a block of empties for an empty bag and a block of items for a full one", function()
            local emptyBag = L.Group({ reagent(empty(REAGENT_BAG, 1)), reagent(empty(REAGENT_BAG, 2)) })
            assert.are.same({ "SPECIALTY_BAG" }, keys(emptyBag))
            assert.are.same({ "5:1", "5:2" }, places(emptyBag[1]))
            local fullBag = L.Group({
                reagent(item(REAGENT_BAG, 1, "CRAFTING")), reagent(item(REAGENT_BAG, 2, "MISC")),
            })
            assert.are.same({ "SPECIALTY_BAG" }, keys(fullBag))
            assert.are.same({ "5:1", "5:2" }, places(fullBag[1]))
        end)

        it("gives no block to a bag whose only slots are pinned", function()
            local sections = L.Group({ reagent(item(REAGENT_BAG, 1, "MISC", 6948)) })
            assert.are.same({ "PINNED" }, keys(sections))
        end)

        it("names the kind GENERIC when bagKind is missing", function()
            local slot = empty(1, 1)
            slot.specialty = true
            assert.are.equal("GENERIC", L.Group({ slot })[1].kind)
        end)

        it("keeps a pending item without a category in its bag's block, not in MISC", function()
            local slot = reagent(item(REAGENT_BAG, 1, nil))
            slot.pending = true
            local sections = L.Group({ slot })
            assert.are.same({ "SPECIALTY_BAG" }, keys(sections))
            assert.are.same({ "5:1" }, places(sections[1]))
        end)

        it("leaves the category of the slots in a block unchanged", function()
            local b = find(L.Group(inventory()), "SPECIALTY_BAG")
            assert.are.equal("CRAFTING", b.slots[1].category)
            assert.are.equal("JUNK", b.slots[2].category)
        end)

        it("returns the pre-feature sections when there is no specialty slot", function()
            local sections = L.Group({
                item(0, 1, "QUEST"), empty(0, 2), item(1, 1, "MISC"), empty(1, 2), item(2, 1, "QUEST"),
            })
            local got = {}
            for i, sec in ipairs(sections) do
                got[i] = { key = sec.key, visible = sec.visible, block = sec.block, slots = places(sec) }
            end
            assert.are.same({
                { key = "QUEST", visible = true, slots = { "0:1", "2:1" } },
                { key = "MISC", visible = true, slots = { "1:1" } },
                { key = "EMPTY", visible = true, slots = { "0:2", "1:2" } },
            }, got)
        end)

        it("makes the block the last section when there is no keyring", function()
            local sections = L.Group({
                item(0, 1, "MISC"), empty(0, 2), reagent(empty(REAGENT_BAG, 1)),
            })
            assert.are.equal("SPECIALTY_BAG", sections[#sections].key)
        end)

        describe("BlockKinds", function()
            it("lists the kinds in block order", function()
                local soul = empty(1, 1)
                soul.specialty, soul.bagKind = true, "SOUL"
                local slots = {
                    item(0, 1, "MISC"), soul, reagent(empty(REAGENT_BAG, 1)), keyring(empty(-2, 1)),
                }
                assert.are.same({ "SOUL", "REAGENT" }, L.BlockKinds(L.Group(slots)))
            end)

            it("is empty without blocks, the keyring not counting", function()
                assert.are.same({}, L.BlockKinds({}))
                assert.are.same({}, L.BlockKinds(L.Group({ item(0, 1, "MISC"), keyring(empty(-2, 1)) })))
            end)

            it("skips hidden and slotless blocks", function()
                assert.are.same({}, L.BlockKinds({
                    { key = "SPECIALTY_BAG", kind = "SOUL", slots = { empty(1, 1) }, visible = false },
                    { key = "SPECIALTY_BAG", kind = "ENCHANTING", slots = {}, visible = true },
                }))
            end)
        end)
    end)

    -- 006 T008: the window is sized for any number of block sections.
    -- Source: research.md R4, contracts/specialty-blocks.md § ns.Layout.
    describe("block sizing with several blocks (006)", function()
        local MODES = { false, true }

        local function blockSection(key, n, firstSlot)
            local sec = section(key, n, firstSlot)
            sec.block = true
            return sec
        end

        it("takes a list of block sizes: {}, { b } and b agree", function()
            for _, separate in ipairs(MODES) do
                for _, n in ipairs({ 0, 1, 16, 60, 100, 142, 180, 220, 500 }) do
                    assert.are.equal(L.ColumnsFor(n, separate), L.ColumnsFor(n, separate, {}), "n=" .. n)
                    for _, b in ipairs({ 0, 1, 4, 20, 600 }) do
                        assert.are.equal(L.ColumnsFor(n, separate, b), L.ColumnsFor(n, separate, { b }),
                            "n=" .. n .. " b=" .. b)
                    end
                end
            end
        end)

        it("rounds each block up to whole rows: two blocks of 1 slot need 2 rows", function()
            -- 140 other slots and one block row fit at 10 columns (15 rows); a second row does not.
            assert.are.equal(10, L.ColumnsFor(142, false, 2))
            assert.are.equal(11, L.ColumnsFor(142, false, { 1, 1 }))
        end)

        it("counts one group per block", function()
            -- 90 other slots and six block rows: 15 rows and 7 groups at 10 columns are too tall.
            assert.are.equal(12, L.ColumnsFor(96, false, { 1, 1, 1, 1, 1, 1 }))
        end)

        it("is never smaller than the one-number form of the sum", function()
            for _, separate in ipairs(MODES) do
                for n = 0, 230, 3 do
                    for _, blocks in ipairs({ { 1, 1 }, { 6, 4 }, { 28, 12 }, { 20, 16, 12, 4 } }) do
                        local sum = 0
                        for _, b in ipairs(blocks) do
                            sum = sum + b
                        end
                        assert.is_true(L.ColumnsFor(n, separate, blocks) >= L.ColumnsFor(n, separate, sum),
                            "n=" .. n .. " sum=" .. sum)
                    end
                end
            end
        end)

        it("does not change the caller's list", function()
            local blocks = { 16, 300 }
            L.ColumnsFor(100, false, blocks)
            assert.are.same({ 16, 300 }, blocks)
        end)

        it("Compute sizes the columns from the list of visible block sizes", function()
            for _, separate in ipairs(MODES) do
                local function sections()
                    local hidden = blockSection("SPECIALTY_BAG", 30, 300)
                    hidden.visible = false
                    return {
                        section("QUEST", 140), blockSection("SPECIALTY_BAG", 1, 200), hidden,
                        blockSection("KEYRING", 1, 250),
                    }
                end
                local columns = L.ColumnsFor(142, separate, { 1, 1 })
                assert.are.same(L.Compute(sections(), { columns = columns, separateGroups = separate }),
                    L.Compute(sections(), { separateGroups = separate }))
            end
        end)

        it("places a reagent and a keyring block on their own rows, the same in both modes", function()
            local D = L.DEFAULTS
            local function run(separate)
                return L.Compute({
                    section("QUEST", 3), section("MISC", 9, 10),
                    blockSection("SPECIALTY_BAG", 11, 100), blockSection("KEYRING", 4, 200),
                }, { columns = 8, separateGroups = separate })
            end
            local function relative(r, first, last)
                local out = {}
                for i = first, last do
                    out[#out + 1] = {
                        x = r.positions[i].x - r.positions[first].x,
                        y = r.positions[i].y - r.positions[first].y,
                    }
                end
                return out
            end
            local flat, sep = run(false), run(true)
            for _, r in ipairs({ flat, sep }) do
                -- Reagent block: slots 13..23 (two rows); keyring block: slots 24..27.
                for _, first in ipairs({ 13, 24 }) do
                    assert.are.equal(D.padding, r.positions[first].x)
                    assert.are.equal(r.positions[first - 1].y + D.cell + D.groupGap, r.positions[first].y)
                end
            end
            assert.are.same(relative(flat, 13, 23), relative(sep, 13, 23))
            assert.are.same(relative(flat, 24, 27), relative(sep, 24, 27))
        end)

        it("fits maxHeight unscaled whenever ColumnsFor returns fewer than 25 columns", function()
            -- n ordinary slots: one run when flat; when separated, the tallest split over the 8
            -- ordinary sections (seven of one row each plus one slot, the last holding the rest).
            local function ordinary(n, columns, separate)
                if not separate then
                    return { section("MISC", n) }
                end
                local out, left = {}, n
                for i = 1, math.min(n, 8) do
                    local after = math.min(n, 8) - i -- sections still to fill, one slot at least
                    local size = after == 0 and left or math.min(columns + 1, left - after)
                    out[i] = section("MISC", size)
                    left = left - size
                end
                return out
            end
            for _, separate in ipairs(MODES) do
                local checked = 0
                for n = 0, 200 do
                    for _, reagentSize in ipairs({ 1, 16, 28, 36 }) do
                        for _, keys in ipairs({ 1, 4, 12, 32 }) do
                            local columns = L.ColumnsFor(n + reagentSize + keys, separate,
                                { reagentSize, keys })
                            if columns < 25 then
                                local sections = ordinary(n, columns, separate)
                                sections[#sections + 1] = blockSection("SPECIALTY_BAG", reagentSize, 300)
                                sections[#sections + 1] = blockSection("KEYRING", keys, 400)
                                local r = L.Compute(sections, { separateGroups = separate })
                                local msg = "n=" .. n .. " b=" .. reagentSize .. "," .. keys
                                assert.is_true(r.height <= L.DEFAULTS.maxHeight, msg)
                                assert.are.equal(1, r.scale, msg)
                                checked = checked + 1
                            end
                        end
                    end
                end
                assert.is_true(checked > 0)
            end
        end)
    end)

    -- 006 T009: several specialty bags at once, one block per bag.
    -- Source: research.md R3, R6, spec.md FR-001, FR-005, FR-006.
    describe("several specialty-bag blocks (006)", function()
        local function item(bag, slot, category)
            return {
                bag = bag, slot = slot, specialty = false, keyring = false,
                facts = { itemID = 1000 + bag * 100 + slot }, category = category, pending = false,
            }
        end

        local function empty(bag, slot)
            return { bag = bag, slot = slot, specialty = false, keyring = false }
        end

        local function special(kind, rec)
            rec.specialty, rec.bagKind = true, kind
            return rec
        end

        local function keyring(rec)
            rec.specialty, rec.keyring = true, true
            return rec
        end

        local function keys(sections)
            local out = {}
            for i, s in ipairs(sections) do
                out[i] = s.key
            end
            return out
        end

        -- Every block as { bag, kind, places }, in section order.
        local function blocks(sections)
            local out = {}
            for _, sec in ipairs(sections) do
                if sec.key == "SPECIALTY_BAG" then
                    local places = {}
                    for i, s in ipairs(sec.slots) do
                        places[i] = s.bag .. ":" .. s.slot
                    end
                    out[#out + 1] = { bag = sec.bag, kind = sec.kind, places = places }
                end
            end
            return out
        end

        it("gives two bags of different kinds one block each, in bag order", function()
            local sections = L.Group({
                item(0, 1, "MISC"), empty(0, 2),
                special("SOUL", empty(3, 1)), special("SOUL", item(3, 2, "MISC")),
                special("REAGENT", item(5, 1, "CRAFTING")), special("REAGENT", empty(5, 2)),
                keyring(item(-2, 1, "MISC")),
            })
            assert.are.same({ "MISC", "EMPTY", "SPECIALTY_BAG", "SPECIALTY_BAG", "KEYRING" },
                keys(sections))
            assert.are.same({
                { bag = 3, kind = "SOUL", places = { "3:2", "3:1" } },
                { bag = 5, kind = "REAGENT", places = { "5:1", "5:2" } },
            }, blocks(sections))
        end)

        it("gives three bags of different kinds one block each, no slot in another's", function()
            local sections = L.Group({
                empty(0, 1),
                special("QUIVER", item(1, 1, "CONSUMABLE")), special("QUIVER", empty(1, 2)),
                special("SOUL", empty(4, 1)), special("SOUL", item(4, 2, "MISC")),
                special("REAGENT", empty(5, 1)), special("REAGENT", item(5, 2, "CRAFTING")),
                keyring(empty(-2, 1)),
            })
            assert.are.same(
                { "EMPTY", "SPECIALTY_BAG", "SPECIALTY_BAG", "SPECIALTY_BAG", "KEYRING" },
                keys(sections))
            assert.are.same({
                { bag = 1, kind = "QUIVER", places = { "1:1", "1:2" } },
                { bag = 4, kind = "SOUL", places = { "4:2", "4:1" } },
                { bag = 5, kind = "REAGENT", places = { "5:2", "5:1" } },
            }, blocks(sections))
        end)

        it("does not split the ordinary sections for a specialty bag in a middle bag slot", function()
            local sections = L.Group({
                item(0, 1, "QUEST"), empty(0, 2), item(1, 1, "MISC"),
                special("SOUL", item(2, 1, "MISC")), special("SOUL", empty(2, 2)),
                item(3, 1, "QUEST"), empty(3, 2), item(4, 1, "MISC"),
            })
            assert.are.same({ "QUEST", "MISC", "EMPTY", "SPECIALTY_BAG" }, keys(sections))
            assert.are.equal(2, #sections[1].slots)
            assert.are.equal(2, #sections[2].slots)
            assert.are.equal(2, #sections[3].slots)
            assert.are.same({ { bag = 2, kind = "SOUL", places = { "2:1", "2:2" } } },
                blocks(sections))
        end)

        it("keeps two bags of the same kind as two blocks, listed twice by BlockKinds", function()
            local sections = L.Group({
                special("SOUL", item(1, 1, "MISC")), special("SOUL", empty(1, 2)),
                special("SOUL", empty(2, 1)), special("SOUL", item(2, 2, "MISC")),
            })
            assert.are.same({
                { bag = 1, kind = "SOUL", places = { "1:1", "1:2" } },
                { bag = 2, kind = "SOUL", places = { "2:2", "2:1" } },
            }, blocks(sections))
            assert.are.same({ "SOUL", "SOUL" }, L.BlockKinds(sections))
        end)

        it("Compute starts each of three blocks on its own row with groupGap, in both modes", function()
            local D = L.DEFAULTS
            -- 3 ordinary slots, then blocks of 10 (two rows), 2 and 4 slots.
            local slots = { item(0, 1, "MISC"), item(0, 2, "MISC"), item(0, 3, "MISC") }
            for i = 1, 10 do
                slots[#slots + 1] = special("SOUL", empty(2, i))
            end
            for i = 1, 2 do
                slots[#slots + 1] = special("REAGENT", empty(5, i))
            end
            for i = 1, 4 do
                slots[#slots + 1] = keyring(empty(-2, i))
            end
            local sections = L.Group(slots)
            assert.are.same({ "MISC", "SPECIALTY_BAG", "SPECIALTY_BAG", "KEYRING" }, keys(sections))
            for _, separate in ipairs({ false, true }) do
                local r = L.Compute(sections, { columns = 8, separateGroups = separate })
                assert.are.equal(19, #r.positions)
                -- First slot of each block: 4, 14 and 16.
                for _, first in ipairs({ 4, 14, 16 }) do
                    assert.are.equal(D.padding, r.positions[first].x)
                    assert.are.equal(r.positions[first - 1].y + D.cell + D.groupGap,
                        r.positions[first].y)
                end
            end
        end)
    end)

    -- 008, research R13: the ordinary empty slots of `lastBag` come last among the empty slots.
    describe("Group with lastBag (008)", function()
        local function item(bag, slot, itemID)
            return { bag = bag, slot = slot, specialty = false, facts = { itemID = itemID }, category = "MISC" }
        end

        local function empty(bag, slot)
            return { bag = bag, slot = slot, specialty = false }
        end

        -- Items, empty slots of bags 0 to 3, the pinned Hearthstone, a specialty bag (4) and the keyring.
        local function inventory()
            return {
                item(0, 1, 100), empty(0, 2),
                empty(1, 1), item(1, 2, 6948), empty(1, 3),
                empty(2, 1), empty(2, 2),
                item(3, 1, 101), empty(3, 2),
                { bag = 4, slot = 1, specialty = true, bagKind = "SOUL", facts = { itemID = 6265 } },
                { bag = 4, slot = 2, specialty = true, bagKind = "SOUL" },
                { bag = -2, slot = 1, specialty = true, keyring = true, facts = { itemID = 9001 } },
                { bag = -2, slot = 2, specialty = true, keyring = true },
            }
        end

        local function byKey(sections, key)
            for _, s in ipairs(sections) do
                if s.key == key then
                    return s
                end
            end
        end

        local function ids(sec)
            local out = {}
            for i, s in ipairs(sec.slots) do
                out[i] = s.bag .. ":" .. s.slot
            end
            return out
        end

        it("puts the empty slots of lastBag after all others, in slot order", function()
            local slots = inventory()
            assert.are.same({ "0:2", "2:1", "2:2", "3:2", "1:1", "1:3" }, ids(byKey(L.Group(slots, 1), "EMPTY")))
            assert.are.same({ "1:1", "1:3", "2:1", "2:2", "3:2", "0:2" }, ids(byKey(L.Group(slots, 0), "EMPTY")))
        end)

        it("keeps the same slots and leaves every other section as it is", function()
            local slots = inventory()
            local usual, ordered = L.Group(slots), L.Group(slots, 1)
            assert.are.equal(#usual, #ordered)
            for i, sec in ipairs(usual) do
                assert.are.equal(sec.key, ordered[i].key)
                if sec.key ~= "EMPTY" then
                    assert.are.same(sec, ordered[i])
                end
            end
            local before, after = byKey(usual, "EMPTY").slots, byKey(ordered, "EMPTY").slots
            assert.are.equal(#before, #after)
            local seen = {}
            for _, s in ipairs(after) do
                seen[s] = true
            end
            for _, s in ipairs(before) do
                assert.is_true(seen[s]) -- the very same record
            end
        end)

        it("gives the usual result for nil, an unknown bag, one without empty slots and a specialty bag", function()
            local slots = inventory()
            slots[#slots + 1] = item(5, 1, 102)
            local usual = L.Group(slots)
            assert.are.same(usual, L.Group(slots, nil))
            for _, lastBag in ipairs({ 9, 5, 4, -2 }) do
                assert.are.same(usual, L.Group(slots, lastBag), "lastBag " .. lastBag)
            end
        end)

        it("leaves lastBag's slots where they are when they are the only empty ones", function()
            local slots = { item(0, 1, 100), empty(1, 1), empty(1, 2) }
            local sections = L.Group(slots, 1)
            assert.are.same(L.Group(slots), sections)
            assert.are.same({ "1:1", "1:2" }, ids(byKey(sections, "EMPTY")))
        end)

        it("does not change the input list or its records", function()
            local slots = inventory()
            local records = {}
            for i, s in ipairs(slots) do
                records[i] = s
            end
            L.Group(slots, 1)
            assert.are.same(inventory(), slots)
            for i, s in ipairs(records) do
                assert.are.equal(s, slots[i])
            end
        end)
    end)
end)
