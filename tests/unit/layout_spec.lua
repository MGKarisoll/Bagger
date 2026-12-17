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

    -- data-model.md height formula.
    local function expectedHeight(opts, headers, rows)
        return 2 * opts.padding + headers * opts.headerHeight + rows * opts.cell + (rows - 1) * opts.gap
    end

    describe("DEFAULTS", function()
        it("holds the data-model values", function()
            local D = L.DEFAULTS
            assert.are.equal(37, D.cell)
            assert.are.equal(2, D.gap)
            assert.are.equal(14, D.headerHeight)
            assert.are.equal(8, D.padding)
            assert.are.equal(1000, D.maxWidth)
            assert.are.equal(620, D.maxHeight)
        end)
    end)

    describe("ColumnsFor", function()
        it("returns 8 for small slot counts, including 0 and 1-6", function()
            for n = 0, 6 do
                assert.are.equal(8, L.ColumnsFor(n), "n=" .. n)
            end
        end)

        it("never returns less than 8 or more than 25", function()
            for _, n in ipairs({ 0, 1, 16, 36, 72, 108, 144, 180, 220, 500, 5000 }) do
                local c = L.ColumnsFor(n)
                assert.is_true(c >= 8 and c <= 25, "n=" .. n .. " c=" .. c)
            end
        end)

        it("returns 25 for a full inventory of 180 slots", function()
            assert.are.equal(25, L.ColumnsFor(180))
        end)

        it("does not shrink as the slot count grows", function()
            local prev = 0
            for n = 0, 260 do
                local c = L.ColumnsFor(n)
                assert.is_true(c >= prev, "n=" .. n)
                prev = c
            end
        end)

        it("picks the smallest count whose worst-case height fits", function()
            local D = L.DEFAULTS
            local function worstHeight(n, columns)
                local rows = math.min(n, 6) + math.ceil(math.max(0, n - 6) / columns)
                return expectedHeight(D, 7, rows)
            end
            for _, n in ipairs({ 20, 60, 100, 140, 180 }) do
                local c = L.ColumnsFor(n)
                assert.is_true(worstHeight(n, c) <= D.maxHeight or c == 25, "fits n=" .. n)
                if c > 8 then
                    assert.is_true(worstHeight(n, c - 1) > D.maxHeight, "minimal n=" .. n)
                end
            end
        end)
    end)

    describe("Compute", function()
        it("fits a single 180-slot section at scale 1", function()
            local r = L.Compute({ section("MISC", 180) }, nil)
            assert.is_true(r.width <= 1000)
            assert.is_true(r.height <= 620)
            assert.are.equal(1, r.scale)
        end)

        it("scales down the 220-slot worst case to fit maxHeight", function()
            local sections = {
                section("QUEST", 1), section("EQUIPMENT", 1), section("CONSUMABLE", 1),
                section("CRAFTING", 1), section("MISC", 1), section("JUNK", 1),
                section("EMPTY", 214),
            }
            local r = L.Compute(sections)
            -- 7 headers, 6 + ceil(214 / 25) = 15 rows at 25 columns.
            assert.are.equal(expectedHeight(L.DEFAULTS, 7, 15), r.height)
            assert.are.equal(697, r.height)
            assert.is_true(r.scale < 1)
            assert.is_true(r.height * r.scale <= 620 + 1e-9)
        end)

        it("returns N positions in bag order for a single section", function()
            local n = 30
            local columns = 8
            local sec = section("MISC", n)
            local r = L.Compute({ sec }, { columns = columns })
            local D = L.DEFAULTS
            local step = D.cell + D.gap
            local count = 0
            for _ in pairs(r.positions) do
                count = count + 1
            end
            assert.are.equal(n, count)
            -- The first slot sits at the left padding, under the section header.
            assert.are.equal(D.padding, r.positions[1].x)
            assert.are.equal(D.padding + D.headerHeight, r.positions[1].y)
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
            for _, n in ipairs({ 1, 7, 8, 9, 36, 180 }) do
                local r = L.Compute({ section("MISC", n) })
                for i = 1, n do
                    local p = r.positions[i]
                    assert.is_true(p.x >= 0 and p.y >= 0, "origin n=" .. n .. " i=" .. i)
                    assert.is_true(p.x + L.DEFAULTS.cell <= r.width, "width n=" .. n .. " i=" .. i)
                    assert.is_true(p.y + L.DEFAULTS.cell <= r.height, "height n=" .. n .. " i=" .. i)
                end
            end
        end)

        it("matches the data-model height formula", function()
            local r = L.Compute({ section("MISC", 30) }, { columns = 8 })
            -- 1 header, ceil(30 / 8) = 4 rows.
            assert.are.equal(expectedHeight(L.DEFAULTS, 1, 4), r.height)
        end)

        it("indexes positions across sections in section order", function()
            local a, b = section("QUEST", 3), section("MISC", 2, 10)
            local r = L.Compute({ a, b }, { columns = 8 })
            assert.is_not_nil(r.positions[5])
            assert.is_nil(r.positions[6])
            -- The second section starts a new row under its own header.
            assert.is_true(r.positions[4].y > r.positions[3].y)
            assert.are.equal(r.positions[1].x, r.positions[4].x)
            assert.is_not_nil(r.headers.QUEST)
            assert.is_not_nil(r.headers.MISC)
            assert.is_true(r.headers.MISC.y > r.headers.QUEST.y)
        end)

        it("skips hidden sections", function()
            local r = L.Compute({ section("QUEST", 0), section("MISC", 2) }, { columns = 8 })
            assert.is_nil(r.headers.QUEST)
            assert.is_not_nil(r.headers.MISC)
            assert.is_not_nil(r.positions[2])
            assert.is_nil(r.positions[3])
        end)

        it("returns a valid minimal size for 0 slots", function()
            for _, sections in ipairs({ {}, { section("MISC", 0) } }) do
                local r = L.Compute(sections)
                assert.is_nil(next(r.positions))
                assert.is_true(type(r.width) == "number" and r.width >= 0)
                assert.is_true(type(r.height) == "number" and r.height >= 0)
                assert.are.equal(1, r.scale)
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

        it("fits the 180-slot worst case (six sections of 1, one of 174) at scale 1", function()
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
            local r = L.Compute(sections)
            assert.is_true(r.width <= 1000, "width " .. r.width)
            assert.is_true(r.height <= 620, "height " .. r.height)
            assert.are.equal(1, r.scale)
        end)
    end)
end)
