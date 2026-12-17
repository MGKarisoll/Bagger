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

-- Events and batching (research R7) -----------------------------------------------------------
-- Entry point for Core's PLAYER_LOGIN step list (wired in T025): ns.Inventory:RegisterEvents().
-- Handlers never touch secure frames; the only UI calls are ns.UI:Refresh / ns.UI:RefreshButtons,
-- which are nil-safe here because ns.UI is loaded later (and decides itself about combat).

Inventory.dirty = {}           -- set: dirty[bag] = true
Inventory.pendingDirty = nil   -- dirty set held back while in combat
Inventory.layoutPending = false
Inventory.useFallbackFlush = false
Inventory.flushScheduled = false

local function markDirty(bag)
    if type(bag) == "number" and bag >= 0 and bag <= maxBag() then
        Inventory.dirty[bag] = true
    end
end

local function inCombat()
    return InCombatLockdown and InCombatLockdown() or false
end

local function callRefresh(dirty)
    local UI = ns.UI
    if UI and UI.Refresh then
        UI:Refresh(dirty)
    end
end

local function callRefreshButtons(affected)
    local UI = ns.UI
    if UI and UI.RefreshButtons and #affected > 0 then
        UI:RefreshButtons(affected)
    end
end

-- Rescans the dirty bags and asks the UI for one re-layout. In combat the rescan still happens
-- (it only reads data) but the re-layout is deferred to PLAYER_REGEN_ENABLED.
function Inventory.Flush()
    Inventory.flushScheduled = false
    local dirty = Inventory.dirty
    if next(dirty) == nil then
        return
    end
    Inventory.dirty = {}
    for bag in pairs(dirty) do
        Inventory.ScanBag(bag)
    end
    if inCombat() then
        local held = Inventory.pendingDirty or {}
        for bag in pairs(dirty) do
            held[bag] = true
        end
        Inventory.pendingDirty = held
        Inventory.layoutPending = true
        return
    end
    callRefresh(dirty)
end

-- Fallback when BAG_UPDATE_DELAYED is unavailable: coalesce one flush per frame.
local oneFrame
local function scheduleFlush()
    if Inventory.flushScheduled then
        return
    end
    Inventory.flushScheduled = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0, Inventory.Flush)
    elseif CreateFrame then
        oneFrame = oneFrame or CreateFrame("Frame")
        oneFrame:SetScript("OnUpdate", function()
            oneFrame:SetScript("OnUpdate", nil)
            Inventory.Flush()
        end)
    end
end

-- Re-reads facts for the given slots (bag, optional slot) and returns the affected records.
local function rereadSlots(bag, slot)
    local affected = {}
    local compat = ns.Compat
    local function one(b, s)
        local list = Inventory.slots[b]
        local rec = list and list[s]
        if rec then
            rec.facts = compat.GetSlotFacts(b, s)
            affected[#affected + 1] = rec
        end
    end
    if type(bag) == "number" and type(slot) == "number" then
        one(bag, slot)
    elseif type(bag) == "number" then
        local list = Inventory.slots[bag]
        for s = 1, list and #list or 0 do
            one(bag, s)
        end
    else
        for b = 0, maxBag() do
            local list = Inventory.slots[b]
            for s = 1, list and #list or 0 do
                one(b, s)
            end
        end
    end
    return affected
end

function Inventory.OnEvent(event, arg1, arg2)
    if event == "BAG_UPDATE" then
        markDirty(arg1)
        if Inventory.useFallbackFlush then
            scheduleFlush()
        end
    elseif event == "BAG_UPDATE_DELAYED" then
        Inventory.Flush()
    elseif event == "ITEM_LOCK_CHANGED" or event == "BAG_UPDATE_COOLDOWN" then
        -- Cosmetic only: no re-classification here (T031 adds it on unlock).
        local slot = event == "ITEM_LOCK_CHANGED" and arg2 or nil
        callRefreshButtons(rereadSlots(arg1, slot))
    elseif event == "PLAYER_REGEN_ENABLED" then
        if Inventory.layoutPending then
            local held = Inventory.pendingDirty
            Inventory.layoutPending = false
            Inventory.pendingDirty = nil
            callRefresh(held or {})
        end
    end
end

local eventFrame

function Inventory:RegisterEvents()
    if eventFrame then
        return
    end
    eventFrame = CreateFrame("Frame")
    eventFrame:SetScript("OnEvent", function(_, event, ...)
        Inventory.OnEvent(event, ...)
    end)
    for _, event in ipairs({ "BAG_UPDATE", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN",
        "PLAYER_REGEN_ENABLED" }) do
        eventFrame:RegisterEvent(event)
    end
    if not pcall(eventFrame.RegisterEvent, eventFrame, "BAG_UPDATE_DELAYED") then
        Inventory.useFallbackFlush = true
    end
end
