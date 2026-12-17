local load = require("tests.helpers.load")

describe("Inventory", function()
    local ns, bags, families

    before_each(function()
        _G.NUM_BAG_SLOTS = 4
        bags, families = {}, {}
        ns = {
            Compat = {
                GetNumSlots = function(bag) return bags[bag] and #bags[bag] or 0 end,
                GetSlotFacts = function(bag, slot) return bags[bag][slot] or nil end,
                GetBagFamily = function(bag) return families[bag] or 0 end,
            },
        }
        load.load("Inventory.lua", ns)
    end)

    after_each(function() _G.NUM_BAG_SLOTS = nil end)

    it("scans slots and counts free/total", function()
        bags[0] = { { itemID = 1 }, false, false }
        bags[1] = { false, { itemID = 2 } }
        ns.Inventory.ScanAll()
        local free, total = ns.Inventory:FreeAndTotal()
        assert.are.equal(3, free)
        assert.are.equal(5, total)
        assert.is_nil(ns.Inventory.slots[0][2].facts)
        assert.are.equal(2, ns.Inventory.slots[1][2].facts.itemID)
    end)

    it("excludes specialty bag slots from both numbers", function()
        bags[0] = { false, false }
        bags[1] = { false, false, false }
        families[1] = 8
        ns.Inventory.ScanAll()
        local free, total = ns.Inventory:FreeAndTotal()
        assert.are.equal(2, free)
        assert.are.equal(2, total)
        assert.is_true(ns.Inventory.slots[1][1].specialty)
        assert.is_false(ns.Inventory.slots[0][1].specialty)
    end)

    it("re-reads specialty and size when a bag is swapped", function()
        bags[1] = { false, false, false }
        ns.Inventory.ScanBag(1)
        assert.is_false(ns.Inventory.slots[1][1].specialty)
        bags[1] = { false }
        families[1] = 4
        ns.Inventory.ScanBag(1)
        assert.are.equal(1, #ns.Inventory.slots[1])
        assert.is_true(ns.Inventory.slots[1][1].specialty)
    end)

    it("keeps records (and buttons) stable across rescans and clears emptied slots", function()
        bags[0] = { { itemID = 1 } }
        ns.Inventory.ScanBag(0)
        local rec = ns.Inventory.slots[0][1]
        rec.button = "btn"
        rec.category = "x"
        bags[0] = { false }
        ns.Inventory.ScanBag(0)
        assert.are.equal(rec, ns.Inventory.slots[0][1])
        assert.are.equal("btn", rec.button)
        assert.is_nil(rec.category)
    end)

    it("ignores bags out of range", function()
        bags[9] = { false }
        ns.Inventory.ScanBag(9)
        assert.is_nil(ns.Inventory.slots[9])
    end)

    it("lists slots in bag then slot order", function()
        bags[2] = { false, false }
        bags[0] = { false }
        ns.Inventory.ScanAll()
        local l = ns.Inventory:SlotList()
        assert.are.equal(3, #l)
        assert.are.same({ 0, 1 }, { l[1].bag, l[1].slot })
        assert.are.same({ 2, 2 }, { l[3].bag, l[3].slot })
    end)
end)
