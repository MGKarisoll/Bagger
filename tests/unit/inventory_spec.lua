local load = require("tests.helpers.load")

describe("Inventory", function()
    local ns, bags, families

    before_each(function()
        _G.NUM_BAG_SLOTS = 4
        bags, families = {}, {}
        ns = {
            Classifier = {
                Classify = function(f)
                    if f.classID == nil then return "MISC", true end
                    return "C" .. f.classID .. (f.quest and "Q" or ""), false
                end,
            },
            Compat = {
                MaxBag = function() return 4 end,
                KeyringBag = function() return nil end,
                GetNumSlots = function(bag) return bags[bag] and #bags[bag] or 0 end,
                GetSlotFacts = function(bag, slot) return bags[bag][slot] or nil end,
                GetBagFamily = function(bag) return families[bag] or 0 end,
            },
        }
        load.load("Logic/BagKinds.lua", ns)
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
        local l = ns.Inventory:OrderedSlots()
        assert.are.equal(3, #l)
        assert.are.same({ 0, 1 }, { l[1].bag, l[1].slot })
        assert.are.same({ 2, 2 }, { l[3].bag, l[3].slot })
    end)
end)

describe("Inventory keyring", function()
    local ns, bags, families, keyring

    before_each(function()
        _G.NUM_BAG_SLOTS = 4
        bags, families, keyring = {}, {}, -1
        ns = {
            Classifier = {
                Classify = function(f)
                    if f.classID == 13 then return "MISC", false end
                    return "C" .. tostring(f.classID), false
                end,
            },
            Compat = {
                MaxBag = function() return 4 end,
                KeyringBag = function() return keyring end,
                GetNumSlots = function(bag) return bags[bag] and #bags[bag] or 0 end,
                GetSlotFacts = function(bag, slot) return bags[bag][slot] or nil end,
                GetBagFamily = function(bag) return families[bag] or 0 end,
            },
        }
        load.load("Logic/BagKinds.lua", ns)
        load.load("Inventory.lua", ns)
        _G.InCombatLockdown = function() return false end
        _G.C_Timer = { After = function() end }
        ns.UI = { Refresh = function() end }
    end)

    after_each(function()
        _G.NUM_BAG_SLOTS = nil
        _G.InCombatLockdown = nil
        _G.C_Timer = nil
    end)

    it("scans the keyring as specialty even though its family is 0, classifying keys as MISC", function()
        bags[0] = { false }
        bags[-1] = { { itemID = 9, classID = 13 }, false, false, false, false, false, false, false }
        ns.Inventory.ScanAll()
        local list = ns.Inventory.slots[-1]
        assert.are.equal(8, #list)
        assert.are.equal(0, ns.Compat.GetBagFamily(-1))
        assert.is_true(list[1].specialty)
        assert.is_true(list[8].specialty)
        assert.are.equal("MISC", list[1].category)
    end)

    it("tags keyring records keyring == true and carried bags false", function()
        bags[0] = { false }
        families[1] = 1
        bags[1] = { false }
        bags[-1] = { { itemID = 9, classID = 13 }, false }
        ns.Inventory.ScanAll()
        assert.is_true(ns.Inventory.slots[-1][1].keyring)
        assert.is_true(ns.Inventory.slots[-1][2].keyring)
        assert.is_true(ns.Inventory.slots[-1][1].specialty)
        assert.is_false(ns.Inventory.slots[0][1].keyring)
        assert.is_false(ns.Inventory.slots[1][1].keyring)
        assert.is_true(ns.Inventory.slots[1][1].specialty)
    end)

    it("gives every record keyring == false when the client has no keyring", function()
        keyring = nil
        bags[0] = { false, false }
        ns.Inventory.ScanAll()
        assert.is_false(ns.Inventory.slots[0][1].keyring)
        assert.is_false(ns.Inventory.slots[0][2].keyring)
    end)

    it("marks and flushes the keyring on BAG_UPDATE(-1) and ignores other non-carried bags", function()
        bags[-1] = { false, false }
        bags[5] = { false }
        bags[-2] = { false }
        ns.Inventory.OnEvent("BAG_UPDATE", -1)
        ns.Inventory.OnEvent("BAG_UPDATE", 5)
        ns.Inventory.OnEvent("BAG_UPDATE", -2)
        assert.are.same({ [-1] = true }, ns.Inventory.dirty)
        ns.Inventory.OnEvent("BAG_UPDATE_DELAYED")
        assert.are.equal(2, #ns.Inventory.slots[-1])
        assert.is_nil(ns.Inventory.slots[5])
        assert.is_nil(ns.Inventory.slots[-2])
    end)

    it("drops records beyond the keyring's current size", function()
        bags[-1] = { false, false, false, false }
        ns.Inventory.ScanBag(-1)
        bags[-1] = { false, false }
        ns.Inventory.ScanBag(-1)
        assert.are.equal(2, #ns.Inventory.slots[-1])
    end)

    it("leaves keyring slots out of FreeAndTotal", function()
        bags[0] = { false, { itemID = 1, classID = 2 } }
        bags[-1] = { false, false, { itemID = 9, classID = 13 } }
        ns.Inventory.ScanAll()
        local free, total = ns.Inventory:FreeAndTotal()
        assert.are.equal(1, free)
        assert.are.equal(2, total)
    end)

    it("reports identical FreeAndTotal whether keyring slots are empty, occupied or absent", function()
        bags[0] = { false, { itemID = 1, classID = 2 }, false }
        bags[-1] = { false, false, false, false }
        ns.Inventory.ScanAll()
        local freeEmpty, totalEmpty = ns.Inventory:FreeAndTotal()

        bags[-1] = { { itemID = 9, classID = 13 }, { itemID = 10, classID = 13 }, false, { itemID = 11, classID = 13 } }
        ns.Inventory.ScanAll()
        local freeFull, totalFull = ns.Inventory:FreeAndTotal()

        keyring = nil
        ns.Inventory.ScanAll()
        local freeNone, totalNone = ns.Inventory:FreeAndTotal()

        assert.are.equal(2, freeEmpty)
        assert.are.equal(3, totalEmpty)
        assert.are.equal(freeEmpty, freeFull)
        assert.are.equal(totalEmpty, totalFull)
        assert.are.equal(freeEmpty, freeNone)
        assert.are.equal(totalEmpty, totalNone)
    end)

    it("keeps a key's category as its own classification (MISC), unaltered by the keyring block", function()
        bags[0] = { { itemID = 1, classID = 2 } }
        bags[-1] = { { itemID = 9, classID = 13 }, false }
        ns.Inventory.ScanAll()
        local key = ns.Inventory.slots[-1][1]
        assert.is_true(key.keyring)
        assert.are.equal("MISC", key.category)
        assert.are.equal("C2", ns.Inventory.slots[0][1].category)
        assert.is_nil(ns.Inventory.slots[-1][2].category)
    end)

    it("orders slots by bag ascending with the keyring last", function()
        bags[-1] = { false, false }
        bags[2] = { false }
        bags[0] = { false, false }
        ns.Inventory.ScanAll()
        local out = ns.Inventory.OrderedSlots(ns.Inventory)
        local seq = {}
        for _, rec in ipairs(out) do seq[#seq + 1] = rec.bag .. ":" .. rec.slot end
        assert.are.same({ "0:1", "0:2", "2:1", "-1:1", "-1:2" }, seq)
    end)

    it("tracks no keyring when KeyringBag() is nil", function()
        keyring = nil
        bags[0] = { false }
        bags[-1] = { false }
        ns.Inventory.ScanAll()
        ns.Inventory.OnEvent("BAG_UPDATE", -1)
        assert.is_nil(ns.Inventory.slots[-1])
        assert.are.same({}, ns.Inventory.dirty)
        assert.are.equal(1, #ns.Inventory:OrderedSlots())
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
            Classifier = {
                Classify = function(f)
                    if f.classID == nil then return "MISC", true end
                    return "C" .. f.classID .. (f.quest and "Q" or ""), false
                end,
            },
            Compat = {
                MaxBag = function() return 4 end,
                KeyringBag = function() return nil end,
                GetNumSlots = function(bag) return bags[bag] and #bags[bag] or 0 end,
                GetSlotFacts = function(bag, slot) return bags[bag][slot] or nil end,
                GetBagFamily = function() return 0 end,
            },
            UI = {
                Refresh = function(_, dirty) refreshes[#refreshes + 1] = dirty end,
                RefreshButtons = function(_, slots) buttons[#buttons + 1] = slots end,
            },
        }
        load.load("Logic/BagKinds.lua", ns)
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

    describe("classification", function()
        local function slot() return ns.Inventory.slots[0][1] end

        it("classifies on scan and clears empty slots", function()
            bags[0] = { { itemID = 1, classID = 2 }, { itemID = 2 }, false }
            ns.Inventory.ScanAll()
            assert.are.equal("C2", slot().category)
            assert.is_false(slot().pending)
            assert.are.equal("MISC", ns.Inventory.slots[0][2].category)
            assert.is_true(ns.Inventory.slots[0][2].pending)
            assert.is_nil(ns.Inventory.slots[0][3].category)
            assert.is_false(ns.Inventory.slots[0][3].pending)
        end)

        it("keeps the previous category while locked", function()
            bags[0] = { { itemID = 1, classID = 2 } }
            ns.Inventory.ScanAll()
            bags[0][1] = { itemID = 1, classID = 7, locked = true }
            ns.Inventory.ScanBag(0)
            assert.are.equal("C2", slot().category)
        end)

        it("classifies normally when locked with no previous category", function()
            bags[0] = { false }
            ns.Inventory.ScanAll()
            bags[0][1] = { itemID = 1, classID = 7, locked = true }
            ns.Inventory.ScanBag(0)
            assert.are.equal("C7", slot().category)
        end)

        it("classifies normally when locked and the itemID differs", function()
            bags[0] = { { itemID = 1, classID = 2 } }
            ns.Inventory.ScanAll()
            bags[0][1] = { itemID = 9, classID = 7, locked = true }
            ns.Inventory.ScanBag(0)
            assert.are.equal("C7", slot().category)
            assert.are.equal(9, slot().classifiedItemID)
        end)

        it("re-classifies on unlock and refreshes only if the category changed", function()
            bags[0] = { { itemID = 1, classID = 2 } }
            ns.Inventory.ScanAll()
            bags[0][1] = { itemID = 1, classID = 7, locked = true }
            ns.Inventory.OnEvent("ITEM_LOCK_CHANGED", 0, 1)
            assert.are.equal("C2", slot().category)
            assert.are.equal(0, #refreshes)
            bags[0][1] = { itemID = 1, classID = 2 }
            ns.Inventory.OnEvent("ITEM_LOCK_CHANGED", 0, 1)
            assert.are.equal(0, #refreshes)
            bags[0][1] = { itemID = 1, classID = 7 }
            ns.Inventory.OnEvent("ITEM_LOCK_CHANGED", 0, 1)
            assert.are.equal("C7", slot().category)
            assert.are.equal(1, #refreshes)
            assert.is_true(refreshes[1][0])
        end)

        it("defers the unlock refresh while in combat", function()
            bags[0] = { { itemID = 1, classID = 2 } }
            ns.Inventory.ScanAll()
            combat = true
            bags[0][1] = { itemID = 1, classID = 7 }
            ns.Inventory.OnEvent("ITEM_LOCK_CHANGED", 0, 1)
            assert.are.equal(0, #refreshes)
            assert.is_true(ns.Inventory.layoutPending)
        end)

        it("GET_ITEM_INFO_RECEIVED re-reads pending slots and refreshes only on change", function()
            bags[0] = { { itemID = 5 }, { itemID = 6 } }
            ns.Inventory.ScanAll()
            assert.is_true(slot().pending)
            ns.Inventory.OnEvent("GET_ITEM_INFO_RECEIVED", 5)
            assert.are.equal(0, #refreshes) -- data still not there: MISC stays MISC
            assert.is_true(slot().pending)
            bags[0][1] = { itemID = 5, classID = 4 }
            ns.Inventory.OnEvent("GET_ITEM_INFO_RECEIVED", 5)
            assert.are.equal("C4", slot().category)
            assert.is_false(slot().pending)
            assert.are.equal(1, #refreshes)
            assert.is_true(refreshes[1][0])
            ns.Inventory.OnEvent("GET_ITEM_INFO_RECEIVED", 5)
            assert.are.equal(1, #refreshes)
            assert.is_true(ns.Inventory.slots[0][2].pending) -- other item untouched
        end)

        it("redraws a re-read slot whose category did not change, without a re-layout (005)", function()
            bags[0] = { { itemID = 5 } }
            ns.Inventory.ScanAll()
            bags[0][1] = { itemID = 5, quality = 2 } -- quality arrived, still no class: MISC stays MISC
            ns.Inventory.OnEvent("GET_ITEM_INFO_RECEIVED", 5)
            assert.are.equal(1, #buttons)
            assert.are.same({ slot() }, buttons[1])
            assert.are.equal(2, slot().facts.quality)
            assert.are.equal(0, #refreshes)
        end)

        it("re-reads a slot that is not pending but has no quality (005)", function()
            bags[0] = { { itemID = 5, classID = 4 } }
            ns.Inventory.ScanAll()
            assert.is_false(slot().pending)
            bags[0][1] = { itemID = 5, classID = 4, quality = 3 }
            ns.Inventory.OnEvent("GET_ITEM_INFO_RECEIVED", 5)
            assert.are.equal(3, slot().facts.quality)
            assert.are.equal(1, #buttons)
            assert.are.equal(0, #refreshes)
        end)

        it("leaves other items and slots with their quality alone (005)", function()
            bags[0] = { { itemID = 5, classID = 4, quality = 3 }, { itemID = 6 }, false }
            ns.Inventory.ScanAll()
            ns.Compat.GetSlotFacts = function() error("must not re-read") end
            ns.Inventory.OnEvent("GET_ITEM_INFO_RECEIVED", 5)
            assert.are.equal(0, #buttons)
            assert.are.equal(0, #refreshes)
        end)

        it("redraws in combat and leaves the re-layout for later (005)", function()
            bags[0] = { { itemID = 5 } }
            ns.Inventory.ScanAll()
            combat = true
            bags[0][1] = { itemID = 5, classID = 4, quality = 2 }
            ns.Inventory.OnEvent("GET_ITEM_INFO_RECEIVED", 5)
            assert.are.equal(1, #buttons)
            assert.are.equal(0, #refreshes)
            assert.is_true(ns.Inventory.layoutPending)
        end)

        it("quest events rescan every bag", function()
            bags[0] = { { itemID = 1, classID = 2 } }
            ns.Inventory.ScanAll()
            bags[0][1] = { itemID = 1, classID = 2, quest = true }
            ns.Inventory.OnEvent("QUEST_ACCEPTED", 1)
            assert.are.equal("C2Q", slot().category)
            assert.are.equal(1, #refreshes)
            bags[0][1] = { itemID = 1, classID = 2 }
            ns.Inventory.OnEvent("QUEST_REMOVED", 1)
            assert.are.equal("C2", slot().category)
            assert.are.equal(2, #refreshes)
        end)
    end)

    it("registers the optional events, skipping ones that fail", function()
        local registered = {}
        _G.CreateFrame = function()
            return {
                SetScript = function() end,
                RegisterEvent = function(_, e)
                    if e == "QUEST_REMOVED" then error("unknown event") end
                    registered[e] = true
                end,
            }
        end
        ns.Inventory.RegisterEvents()
        _G.CreateFrame = nil
        assert.is_true(registered.GET_ITEM_INFO_RECEIVED)
        assert.is_true(registered.QUEST_ACCEPTED)
        assert.is_nil(registered.QUEST_REMOVED)
    end)
end)

-- 003 (contracts/sort.md § ns.Inventory): rec.family and the two notifications to ns.Sorter.
describe("Inventory for sorting", function()
    local ns, bags, families, keyring, log

    before_each(function()
        _G.NUM_BAG_SLOTS = 4
        bags, families, keyring, log = {}, {}, nil, {}
        _G.InCombatLockdown = function() return false end
        _G.C_Timer = { After = function() end }
        ns = {
            Classifier = { Classify = function() return "MISC", false end },
            Compat = {
                MaxBag = function() return 4 end,
                KeyringBag = function() return keyring end,
                GetNumSlots = function(bag) return bags[bag] and #bags[bag] or 0 end,
                GetSlotFacts = function(bag, slot) return bags[bag][slot] or nil end,
                GetBagFamily = function(bag) return families[bag] or 0 end,
            },
            UI = {
                Refresh = function() log[#log + 1] = "refresh" end,
                RefreshButtons = function() log[#log + 1] = "buttons" end,
            },
        }
        load.load("Logic/BagKinds.lua", ns)
        load.load("Inventory.lua", ns)
    end)

    after_each(function()
        _G.NUM_BAG_SLOTS, _G.InCombatLockdown, _G.C_Timer = nil, nil, nil
    end)

    local function withSorter()
        ns.Sorter = {
            OnBagsSettled = function() log[#log + 1] = "settled" end,
            OnLockChanged = function(bag, slot)
                local rec = slot and ns.Inventory.slots[bag] and ns.Inventory.slots[bag][slot]
                log[#log + 1] = { "lock", bag, slot, rec and rec.facts and rec.facts.locked }
            end,
        }
    end

    describe("rec.family", function()
        it("is the bag's family, 0 for general-purpose bags", function()
            bags[0] = { false, { itemID = 1 } }
            bags[1] = { false }
            bags[2] = { false, false }
            families[2] = 8
            ns.Inventory.ScanAll()
            assert.equal(0, ns.Inventory.slots[0][1].family)
            assert.equal(0, ns.Inventory.slots[0][2].family)
            assert.equal(0, ns.Inventory.slots[1][1].family)
            assert.equal(8, ns.Inventory.slots[2][1].family)
            assert.equal(8, ns.Inventory.slots[2][2].family)
        end)

        it("is 0 for the keyring, whatever the API says", function()
            keyring = -1
            bags[-1] = { false, { itemID = 9 } }
            families[-1] = 256
            ns.Inventory.ScanAll()
            assert.equal(0, ns.Inventory.slots[-1][1].family)
            assert.equal(0, ns.Inventory.slots[-1][2].family)
            assert.is_true(ns.Inventory.slots[-1][1].specialty)
        end)

        it("is re-read when a bag is swapped", function()
            bags[1] = { false }
            ns.Inventory.ScanBag(1)
            assert.equal(0, ns.Inventory.slots[1][1].family)
            families[1] = 4
            ns.Inventory.ScanBag(1)
            assert.equal(4, ns.Inventory.slots[1][1].family)
            families[1] = nil
            ns.Inventory.ScanBag(1)
            assert.equal(0, ns.Inventory.slots[1][1].family)
        end)
    end)

    -- T038: the reagent bag reports family 0 but is a specialty bag (checklist S4).
    describe("rec.reagentBag", function()
        before_each(function()
            ns.Compat.MaxBag = function() return 5 end
            ns.Compat.IsReagentBag = function(bag) return bag == 5 end
        end)

        it("marks the reagent bag as a specialty bag although its family is 0", function()
            bags[0] = { false }
            bags[4] = { false }
            bags[5] = { false, { itemID = 7 } }
            ns.Inventory.ScanAll()
            assert.is_true(ns.Inventory.slots[5][1].reagentBag)
            assert.is_true(ns.Inventory.slots[5][2].reagentBag)
            assert.is_true(ns.Inventory.slots[5][1].specialty)
            assert.equal(0, ns.Inventory.slots[5][1].family)
            assert.is_false(ns.Inventory.slots[0][1].reagentBag)
            assert.is_false(ns.Inventory.slots[4][1].reagentBag)
            assert.is_false(ns.Inventory.slots[4][1].specialty)
        end)

        it("is false for the keyring and for a family bag", function()
            keyring = -1
            bags[-1] = { false }
            bags[2] = { false }
            families[2] = 8
            ns.Inventory.ScanAll()
            assert.is_false(ns.Inventory.slots[-1][1].reagentBag)
            assert.is_false(ns.Inventory.slots[2][1].reagentBag)
            assert.is_true(ns.Inventory.slots[2][1].specialty)
        end)

        it("is nil-safe when Compat has no IsReagentBag", function()
            ns.Compat.IsReagentBag = nil
            bags[5] = { false }
            ns.Inventory.ScanAll()
            assert.is_false(ns.Inventory.slots[5][1].reagentBag)
            assert.is_false(ns.Inventory.slots[5][1].specialty)
        end)

        it("leaves the reagent bag's slots out of the free/total numbers", function()
            bags[0] = { false, { itemID = 1 } }
            bags[5] = { false, false, { itemID = 7 } }
            ns.Inventory.ScanAll()
            local free, total = ns.Inventory:FreeAndTotal()
            assert.equal(1, free)
            assert.equal(2, total)
        end)
    end)

    -- 006 (contracts/specialty-blocks.md § ns.Inventory): the bag kind of specialty-bag slots.
    describe("rec.bagKind", function()
        before_each(function()
            ns.Compat.MaxBag = function() return 5 end
            ns.Compat.IsReagentBag = function(bag) return bag == 5 and bags.reagent ~= false end
        end)

        it("is the family's kind for a family bag", function()
            bags[2] = { false, { itemID = 1 } }
            families[2] = 4
            ns.Inventory.ScanAll()
            assert.equal("SOUL", ns.Inventory.slots[2][1].bagKind)
            assert.equal("SOUL", ns.Inventory.slots[2][2].bagKind)
        end)

        it("is REAGENT for the reagent bag, whose family is 0", function()
            bags[5] = { false, { itemID = 7 } }
            ns.Inventory.ScanAll()
            assert.equal(0, ns.Inventory.slots[5][1].family)
            assert.equal("REAGENT", ns.Inventory.slots[5][1].bagKind)
            assert.equal("REAGENT", ns.Inventory.slots[5][2].bagKind)
        end)

        it("is nil for an ordinary bag and for the keyring", function()
            keyring = -1
            bags[0] = { false }
            bags[1] = { { itemID = 1 } }
            bags[-1] = { false, { itemID = 9 } }
            families[-1] = 256
            ns.Inventory.ScanAll()
            assert.is_nil(ns.Inventory.slots[0][1].bagKind)
            assert.is_nil(ns.Inventory.slots[1][1].bagKind)
            assert.is_nil(ns.Inventory.slots[-1][1].bagKind)
            assert.is_nil(ns.Inventory.slots[-1][2].bagKind)
        end)

        it("is re-derived when a bag is swapped", function()
            bags[1] = { false }
            families[1] = 4
            ns.Inventory.ScanBag(1)
            assert.equal("SOUL", ns.Inventory.slots[1][1].bagKind)
            families[1] = 1
            ns.Inventory.ScanBag(1)
            assert.equal("QUIVER", ns.Inventory.slots[1][1].bagKind)
            families[1] = 0
            ns.Inventory.ScanBag(1)
            assert.is_nil(ns.Inventory.slots[1][1].bagKind)
        end)

        it("is cleared when the reagent bag is replaced by an ordinary bag", function()
            bags[5] = { false }
            ns.Inventory.ScanBag(5)
            assert.equal("REAGENT", ns.Inventory.slots[5][1].bagKind)
            bags.reagent = false
            ns.Inventory.ScanBag(5)
            assert.is_nil(ns.Inventory.slots[5][1].bagKind)
        end)

        it("follows a specialty bag being equipped, removed and swapped in OrderedSlots", function()
            local function listed()
                ns.Inventory.ScanAll()
                local out = {}
                for i, rec in ipairs(ns.Inventory:OrderedSlots()) do
                    out[i] = rec.bag .. ":" .. rec.slot .. ":" .. tostring(rec.bagKind)
                end
                return out
            end
            bags[0] = { false }
            assert.same({ "0:1:nil" }, listed())

            bags[2], families[2] = { false, { itemID = 1 } }, 4
            assert.same({ "0:1:nil", "2:1:SOUL", "2:2:SOUL" }, listed())

            bags[2], families[2] = nil, nil
            assert.same({ "0:1:nil" }, listed())

            bags[2], families[2] = { false, false }, 4
            listed()
            bags[2], families[2] = { false, false, false }, 1
            assert.same({ "0:1:nil", "2:1:QUIVER", "2:2:QUIVER", "2:3:QUIVER" }, listed())

            bags[2], families[2] = { false }, 0
            assert.same({ "0:1:nil", "2:1:nil" }, listed())
        end)

        it("leaves FreeAndTotal as before for the same bags", function()
            keyring = -1
            bags[0] = { false, { itemID = 1 } }
            bags[2] = { false, false }
            families[2] = 4
            bags[5] = { false, { itemID = 7 } }
            bags[-1] = { false }
            ns.Inventory.ScanAll()
            local free, total = ns.Inventory:FreeAndTotal()
            assert.equal(1, free)
            assert.equal(2, total)
        end)
    end)

    describe("Flush", function()
        it("calls ns.Sorter.OnBagsSettled after the refresh request when a bag was rescanned", function()
            withSorter()
            bags[0] = { false }
            ns.Inventory.OnEvent("BAG_UPDATE", 0)
            ns.Inventory.OnEvent("BAG_UPDATE_DELAYED")
            assert.same({ "refresh", "settled" }, log)
        end)

        it("does not call it when it returns early (no dirty bag)", function()
            withSorter()
            ns.Inventory.OnEvent("BAG_UPDATE_DELAYED")
            ns.Inventory.Flush()
            assert.same({}, log)
        end)

        -- The client does not always name a removed or added bag in BAG_UPDATE (006 T017).
        it("rescans a bag whose size changed, though BAG_UPDATE did not name it", function()
            bags[0] = { false }
            bags[1] = { false, false }
            ns.Inventory.ScanAll()

            bags[1] = nil
            ns.Inventory.OnEvent("BAG_UPDATE", 0)
            ns.Inventory.OnEvent("BAG_UPDATE_DELAYED")
            assert.are.equal(0, #ns.Inventory.slots[1])
            assert.are.equal(1, #ns.Inventory:OrderedSlots())

            bags[1] = { false, false, false }
            ns.Inventory.OnEvent("BAG_UPDATE_DELAYED")
            assert.are.equal(3, #ns.Inventory.slots[1])
        end)

        it("is nil-safe without ns.Sorter or without the function", function()
            bags[0] = { false }
            ns.Inventory.OnEvent("BAG_UPDATE", 0)
            assert.has_no.errors(function() ns.Inventory.OnEvent("BAG_UPDATE_DELAYED") end)
            ns.Sorter = {}
            ns.Inventory.OnEvent("BAG_UPDATE", 0)
            assert.has_no.errors(function() ns.Inventory.OnEvent("BAG_UPDATE_DELAYED") end)
        end)
    end)

    describe("ITEM_LOCK_CHANGED", function()
        before_each(function()
            bags[0] = { { itemID = 1, locked = false }, false }
            ns.Inventory.ScanAll()
        end)

        it("calls ns.Sorter.OnLockChanged(bag, slot) after the slot was re-read", function()
            withSorter()
            bags[0][1] = { itemID = 1, locked = true }
            ns.Inventory.OnEvent("ITEM_LOCK_CHANGED", 0, 1)
            assert.same({ "lock", 0, 1, true }, log[#log])
        end)

        it("passes a nil slot through (equipped gear)", function()
            withSorter()
            ns.Inventory.OnEvent("ITEM_LOCK_CHANGED", 16, nil)
            assert.same({ "lock", 16 }, log[#log])
        end)

        it("does not call it for other events", function()
            withSorter()
            ns.Inventory.OnEvent("BAG_UPDATE_COOLDOWN")
            for _, entry in ipairs(log) do
                assert.is_not_table(entry)
            end
        end)

        it("is nil-safe without ns.Sorter or without the function", function()
            assert.has_no.errors(function() ns.Inventory.OnEvent("ITEM_LOCK_CHANGED", 0, 1) end)
            ns.Sorter = {}
            assert.has_no.errors(function() ns.Inventory.OnEvent("ITEM_LOCK_CHANGED", 0, 1) end)
        end)
    end)
end)

-- 008 (contracts/empty-bag.md § ns.Inventory, research R11, R12): the steady window.
describe("Inventory for the steady window", function()
    local ns, bags, combat, log

    before_each(function()
        _G.NUM_BAG_SLOTS = 4
        bags, combat, log = {}, false, {}
        _G.InCombatLockdown = function() return combat end
        _G.C_Timer = { After = function() end }
        ns = {
            Classifier = { Classify = function(f) return "C" .. tostring(f.classID), false end },
            Compat = {
                MaxBag = function() return 4 end,
                KeyringBag = function() return nil end,
                GetNumSlots = function(bag) return bags[bag] and #bags[bag] or 0 end,
                GetSlotFacts = function(bag, slot) return bags[bag][slot] or nil end,
                GetBagFamily = function() return 0 end,
            },
            UI = {
                Refresh = function(_, dirty) log[#log + 1] = { "refresh", dirty } end,
                RefreshButtons = function() log[#log + 1] = { "buttons" } end,
                RefreshContents = function()
                    local rec = ns.Inventory.slots[0][2]
                    log[#log + 1] = { "contents", rec.facts and rec.facts.itemID }
                end,
            },
            Sorter = { OnBagsSettled = function() log[#log + 1] = { "settled" } end },
        }
        load.load("Logic/BagKinds.lua", ns)
        load.load("Inventory.lua", ns)
        bags[0] = { { itemID = 1, classID = 2 }, false }
        ns.Inventory.ScanAll()
    end)

    after_each(function()
        _G.NUM_BAG_SLOTS, _G.InCombatLockdown, _G.C_Timer = nil, nil, nil
    end)

    local function change(itemID)
        bags[0][2] = itemID and { itemID = itemID, classID = 2 } or false
        ns.Inventory.OnEvent("BAG_UPDATE", 0)
        ns.Inventory.OnEvent("BAG_UPDATE_DELAYED")
    end

    it("calls RefreshContents once in a flush in combat, on the new scan, before OnBagsSettled", function()
        combat = true
        change(5)
        assert.are.same({ { "contents", 5 }, { "settled" } }, log)
    end)

    it("still asks for the held layout when combat ends", function()
        combat = true
        change(5)
        log = {}
        combat = false
        ns.Inventory.OnEvent("PLAYER_REGEN_ENABLED")
        assert.are.same({ { "refresh", { [0] = true } } }, log)
    end)

    it("does not call RefreshContents out of combat", function()
        change(5)
        assert.are.same({ { "refresh", { [0] = true } }, { "settled" } }, log)
    end)

    it("does not call RefreshContents in a flush with nothing to rescan", function()
        combat = true
        ns.Inventory.Flush()
        assert.are.same({}, log)
    end)

    it("leaves lock events and late item data in combat to RefreshButtons", function()
        combat = true
        bags[0][1] = { itemID = 1, classID = 7 }
        ns.Inventory.OnEvent("ITEM_LOCK_CHANGED", 0, 1)
        bags[0][1] = { itemID = 1, classID = 4 }
        ns.Inventory.OnItemInfo(1)
        assert.are.same({ { "buttons" }, { "buttons" } }, log)
        assert.is_true(ns.Inventory.layoutPending)
    end)

    it("is nil-safe in combat without the function or without ns.UI", function()
        combat = true
        ns.UI.RefreshContents = nil
        assert.has_no.errors(function() change(5) end)
        assert.are.same({ { "settled" } }, log)
        ns.UI = nil
        assert.has_no.errors(function() change(6) end)
        assert.is_true(ns.Inventory.layoutPending)
    end)

    it("drops the waiting layout on OnLaidOut and nothing else", function()
        combat = true
        change(5)
        ns.Inventory.OnEvent("BAG_UPDATE", 1)
        local rec = ns.Inventory.slots[0][2]
        ns.Inventory.OnLaidOut()
        assert.is_false(ns.Inventory.layoutPending)
        assert.is_nil(ns.Inventory.pendingDirty)
        assert.are.same({ [1] = true }, ns.Inventory.dirty)
        assert.are.equal(rec, ns.Inventory.slots[0][2])
        assert.are.equal(5, rec.facts.itemID)
        log = {}
        combat = false
        ns.Inventory.OnEvent("PLAYER_REGEN_ENABLED")
        assert.are.same({}, log)
    end)

    it("holds a later change in combat again after OnLaidOut", function()
        combat = true
        change(5)
        ns.Inventory.OnLaidOut()
        change(nil)
        assert.is_true(ns.Inventory.layoutPending)
        log = {}
        combat = false
        ns.Inventory.OnEvent("PLAYER_REGEN_ENABLED")
        assert.are.same({ { "refresh", { [0] = true } } }, log)
    end)
end)
