-- Inventory: the BagSlot table and bag scanning (no events, no classification, no UI here).
-- See specs/001-combined-bag-categories/data-model.md § BagSlot and § Free-slot count,
-- contracts/modules.md § ns.Inventory, research R13.
local _, ns = ...

local Inventory = {}
ns.Inventory = Inventory

-- slots[bag][slot] = BagSlot { bag, slot, specialty, facts, category, pending, button }
Inventory.slots = {}

local function maxBag()
    return NUM_BAG_SLOTS or 4
end

-- Re-reads one bag through ns.Compat. Specialty is re-derived on every scan so a swapped bag is
-- picked up; records past the bag's current size are dropped. Records are reused so a pooled
-- button stays attached to its (bag, slot).
function Inventory.ScanBag(bag)
    if type(bag) ~= "number" or bag < 0 or bag > maxBag() then
        return
    end
    local compat = ns.Compat
    local size = compat.GetNumSlots(bag)
    local specialty = compat.GetBagFamily(bag) ~= 0
    local list = Inventory.slots[bag]
    if not list then
        list = {}
        Inventory.slots[bag] = list
    end
    for slot = 1, size do
        local rec = list[slot]
        if not rec then
            rec = { bag = bag, slot = slot, pending = false }
            list[slot] = rec
        end
        rec.specialty = specialty
        rec.facts = compat.GetSlotFacts(bag, slot)
        if rec.facts == nil then
            rec.category = nil
            rec.pending = false
        end
    end
    for slot = #list, size + 1, -1 do
        list[slot] = nil
    end
end

function Inventory.ScanAll()
    for bag = 0, maxBag() do
        Inventory.ScanBag(bag)
    end
end

-- All BagSlot records as a flat list: bag ascending, slot ascending (input for ns.Layout.Group).
function Inventory:SlotList()
    local out = {}
    for bag = 0, maxBag() do
        local list = self.slots[bag]
        if list then
            for slot = 1, #list do
                out[#out + 1] = list[slot]
            end
        end
    end
    return out
end

-- free, total over general-purpose slots only; specialty slots are in neither number (FR-005).
function Inventory:FreeAndTotal()
    local free, total = 0, 0
    for bag = 0, maxBag() do
        local list = self.slots[bag]
        if list then
            for slot = 1, #list do
                local rec = list[slot]
                if not rec.specialty then
                    total = total + 1
                    if rec.facts == nil then
                        free = free + 1
                    end
                end
            end
        end
    end
    return free, total
end
