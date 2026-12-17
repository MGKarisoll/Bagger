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

        it("returns 12 flat and 22 separated for a full inventory of 180 slots", function()
            assert.are.equal(12, L.ColumnsFor(180))
            assert.are.equal(22, L.ColumnsFor(180, true))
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
                    local rows = math.min(n, 6) + math.ceil(math.max(0, n - 6) / columns)
                    return expectedHeight(D, rows, math.min(n, 7))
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

        it("puts general-purpose empty slots first, then specialty, each in bag order", function()
            local slots = {
                emptySlot(0, 1, false),
                emptySlot(1, 1, true),
                emptySlot(1, 2, true),
                emptySlot(2, 1, false),
                emptySlot(2, 2, false),
                emptySlot(3, 1, true),
            }
            local sections = L.Group(slots)
            local e = find(sections, "EMPTY")
            assert.is_not_nil(e)
            local got = {}
            for i, s in ipairs(e.slots) do
                got[i] = s.bag .. ":" .. s.slot .. ":" .. tostring(s.specialty)
            end
            assert.are.same({
                "0:1:false", "2:1:false", "2:2:false",
                "1:1:true", "1:2:true", "3:1:true",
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

        it("keeps a specialty-only EMPTY section visible", function()
            local e = find(L.Group({ emptySlot(1, 1, true) }), "EMPTY")
            assert.is_not_nil(e)
            assert.are.equal(1, #e.slots)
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

        it("keeps EMPTY when only specialty slots are empty", function()
            local sections = L.Group({ item(0, 1, "MISC"), empty(1, 1, true) })
            assert.are.same({ "MISC", "EMPTY" }, keys(sections))
            assert.are.same({ "1:1" }, ids(find(sections, "EMPTY")))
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

        it("lists general-purpose empty slots before specialty ones, mixed with items", function()
            local slots = {
                empty(0, 1), item(0, 2, "MISC"), empty(1, 1, true),
                empty(2, 1), item(2, 2, "QUEST"), empty(3, 1, true),
            }
            local sections = L.Group(slots)
            assert.are.same({ "0:1", "2:1", "1:1", "3:1" }, ids(find(sections, "EMPTY")))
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
end)
