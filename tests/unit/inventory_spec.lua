local load = require("tests.helpers.load")

describe("Inventory", function()
    local ns, bags, families

    before_each(function()
        _G.NUM_BAG_SLOTS = 4
        bags, families = {}, {}
        ns = {
            Compat = {
                MaxBag = function() return 4 end,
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

describe("Inventory events", function()
    local ns, bags, refreshes, buttons, timers, combat

    before_each(function()
        _G.NUM_BAG_SLOTS = 4
        bags, refreshes, buttons, timers, combat = {}, {}, {}, {}, false
        _G.InCombatLockdown = function() return combat end
        _G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
        ns = {
            Compat = {
                MaxBag = function() return 4 end,
                GetNumSlots = function(bag) return bags[bag] and #bags[bag] or 0 end,
                GetSlotFacts = function(bag, slot) return bags[bag][slot] or nil end,
                GetBagFamily = function() return 0 end,
            },
            UI = {
                Refresh = function(_, dirty) refreshes[#refreshes + 1] = dirty end,
                RefreshButtons = function(_, slots) buttons[#buttons + 1] = slots end,
            },
        }
        load.load("Inventory.lua", ns)
        bags[0] = { { itemID = 1 }, false }
        ns.Inventory.ScanAll()
    end)

    after_each(function()
        _G.NUM_BAG_SLOTS, _G.InCombatLockdown, _G.C_Timer = nil, nil, nil
    end)

    it("batches many BAG_UPDATEs into one flush", function()
        bags[0][2] = { itemID = 5 }
        ns.Inventory.OnEvent("BAG_UPDATE", 0)
        ns.Inventory.OnEvent("BAG_UPDATE", 0)
        ns.Inventory.OnEvent("BAG_UPDATE", 99)
        assert.are.equal(0, #refreshes)
        ns.Inventory.OnEvent("BAG_UPDATE_DELAYED")
        assert.are.equal(1, #refreshes)
        assert.is_true(refreshes[1][0])
        assert.are.equal(5, ns.Inventory.slots[0][2].facts.itemID)
        ns.Inventory.OnEvent("BAG_UPDATE_DELAYED")
        assert.are.equal(1, #refreshes)
    end)

    it("cosmetic events only refresh buttons", function()
        bags[0][1] = { itemID = 1, locked = true }
        ns.Inventory.OnEvent("ITEM_LOCK_CHANGED", 0, 1)
        assert.are.equal(1, #buttons)
        assert.are.equal(1, #buttons[1])
        assert.is_true(ns.Inventory.slots[0][1].facts.locked)
        ns.Inventory.OnEvent("BAG_UPDATE_COOLDOWN", 0)
        assert.are.equal(2, #buttons)
        assert.are.equal(2, #buttons[2])
        assert.are.equal(0, #refreshes)
    end)

    it("defers the re-layout while in combat", function()
        combat = true
        ns.Inventory.OnEvent("BAG_UPDATE", 0)
        ns.Inventory.OnEvent("BAG_UPDATE_DELAYED")
        assert.are.equal(0, #refreshes)
        combat = false
        ns.Inventory.OnEvent("PLAYER_REGEN_ENABLED")
        assert.are.equal(1, #refreshes)
        assert.is_true(refreshes[1][0])
        ns.Inventory.OnEvent("PLAYER_REGEN_ENABLED")
        assert.are.equal(1, #refreshes)
    end)

    it("is nil-safe without ns.UI", function()
        ns.UI = nil
        ns.Inventory.OnEvent("BAG_UPDATE", 0)
        ns.Inventory.OnEvent("BAG_UPDATE_DELAYED")
        ns.Inventory.OnEvent("ITEM_LOCK_CHANGED", 0, 1)
    end)

    it("falls back to C_Timer when BAG_UPDATE_DELAYED cannot be registered", function()
        local registered = {}
        _G.CreateFrame = function()
            return {
                SetScript = function() end,
                RegisterEvent = function(_, e)
                    if e == "BAG_UPDATE_DELAYED" then error("unknown event") end
                    registered[e] = true
                end,
            }
        end
        ns.Inventory.RegisterEvents()
        _G.CreateFrame = nil
        assert.is_true(registered.BAG_UPDATE)
        assert.is_true(ns.Inventory.useFallbackFlush)
        ns.Inventory.OnEvent("BAG_UPDATE", 0)
        ns.Inventory.OnEvent("BAG_UPDATE", 1)
        assert.are.equal(1, #timers)
        timers[1]()
        assert.are.equal(1, #refreshes)
    end)
end)
