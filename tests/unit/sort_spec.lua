-- Spec for Logic/Sort.lua (003): the sort order, the move planner and the run state machine.
-- See specs/003-sort-bags-button/contracts/sort.md § ns.Sort and data-model.md.
local load = require("tests.helpers.load").load

local function newNS()
    local ns = {}
    load("Logic/Categories.lua", ns)
    load("Logic/Layout.lua", ns)
    load("Logic/Sort.lua", ns)
    return ns
end

-- Item facts as ns.Compat.GetSlotFacts gives them. Defaults: a common, ready, unstackable item.
local function facts(itemID, o)
    o = o or {}
    return {
        itemID = itemID,
        count = o.count or 1,
        quality = o.quality == nil and 1 or o.quality,
        classID = o.classID == nil and 15 or o.classID,
        subclassID = o.subclassID == nil and 0 or o.subclassID,
        maxStack = o.maxStack == nil and 1 or o.maxStack,
        itemFamily = o.itemFamily,
        locked = o.locked and true or false,
        link = o.link,
    }
end

-- A BagSlot record. `f` is nil for an empty slot.
local function slot(bag, index, category, f, o)
    o = o or {}
    return {
        bag = bag,
        slot = index,
        category = f and (category or "MISC") or nil,
        facts = f,
        specialty = o.specialty and true or false,
        family = o.family or 0,
        keyring = o.keyring and true or false,
    }
end

describe("Sort basics", function()
    local ns, Sort

    before_each(function()
        ns = newNS()
        Sort = ns.Sort
    end)

    it("BATCH is 1", function()
        assert.equal(1, Sort.BATCH)
    end)

    describe("Sortable", function()
        it("is false only for keyring == true", function()
            assert.is_true(Sort.Sortable(slot(0, 1)))
            assert.is_true(Sort.Sortable(slot(1, 1, "MISC", facts(5))))
            assert.is_true(Sort.Sortable(slot(2, 1, nil, nil, { specialty = true, family = 4 })))
            assert.is_true(Sort.Sortable({ bag = 0, slot = 1 }))
            assert.is_false(Sort.Sortable(slot(-1, 1, nil, nil, { keyring = true, specialty = true })))
            assert.is_false(Sort.Sortable(slot(-1, 2, "MISC", facts(9), { keyring = true })))
        end)
    end)

    describe("Less (pinned, category, bag order)", function()
        it("puts pinned items first", function()
            local hearth = slot(0, 5, "MISC", facts(6948))
            local quest = slot(0, 1, "QUEST", facts(10))
            assert.is_true(Sort.Less(hearth, quest))
            assert.is_false(Sort.Less(quest, hearth))
        end)

        it("orders pinned items by their place in ns.Layout.PINNED_ITEMS", function()
            ns.Layout.PINNED_ITEMS = { 6948, 777, 555 }
            local a = slot(0, 9, "JUNK", facts(6948))
            local b = slot(0, 2, "QUEST", facts(777))
            local c = slot(0, 1, "QUEST", facts(555))
            assert.is_true(Sort.Less(a, b))
            assert.is_true(Sort.Less(b, c))
            assert.is_true(Sort.Less(a, c))
            assert.is_false(Sort.Less(c, b))
        end)

        it("follows the ns.Categories display order", function()
            local order = { "QUEST", "EQUIPMENT", "CONSUMABLE", "CRAFTING", "MISC", "JUNK" }
            for i = 1, #order - 1 do
                -- The earlier category sits later in the bags, so bag order cannot decide.
                local first = slot(1, 1, order[i], facts(100 + i))
                local second = slot(0, 1, order[i + 1], facts(100 + i))
                assert.is_true(Sort.Less(first, second), order[i] .. " before " .. order[i + 1])
                assert.is_false(Sort.Less(second, first))
            end
        end)

        it("counts an unknown or missing category as MISC", function()
            local unknown = slot(0, 1, "NO_SUCH", facts(1))
            local missing = slot(0, 2, "MISC", facts(1))
            missing.category = nil
            local crafting = slot(0, 3, "CRAFTING", facts(1))
            local junk = slot(0, 4, "JUNK", facts(1))
            assert.is_true(Sort.Less(crafting, unknown))
            assert.is_true(Sort.Less(unknown, junk))
            assert.is_true(Sort.Less(crafting, missing))
            assert.is_true(Sort.Less(missing, junk))
        end)

        it("uses bag order only as the final tie-break", function()
            local a = slot(0, 3, "MISC", facts(1))
            local b = slot(0, 4, "MISC", facts(1))
            local c = slot(1, 1, "MISC", facts(1))
            assert.is_true(Sort.Less(a, b))
            assert.is_true(Sort.Less(b, c))
            assert.is_false(Sort.Less(b, a))
            assert.is_false(Sort.Less(c, a))
            -- A later bag position does not beat an earlier category.
            assert.is_true(Sort.Less(slot(3, 9, "QUEST", facts(1)), a))
        end)

        it("is a strict order: never Less(a, a)", function()
            for _, s in ipairs({ slot(0, 1, "MISC", facts(1)), slot(0, 2, "QUEST", facts(6948)),
                slot(2, 7, "NO_SUCH", facts(3)) }) do
                assert.is_false(Sort.Less(s, s))
            end
        end)
    end)
end)
