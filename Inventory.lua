-- Inventory: the BagSlot table, bag scanning, classification and inventory events.
-- See specs/001-combined-bag-categories/data-model.md § BagSlot and § Free-slot count,
-- contracts/modules.md § ns.Inventory, research R13;
-- specs/008-shift-right-click-empty-bag/contracts/empty-bag.md § ns.Inventory, research R11, R12.
local _, ns = ...

local Inventory = {}
ns.Inventory = Inventory

-- slots[bag][slot] = BagSlot { bag, slot, specialty, family, keyring, reagentBag, bagKind, facts,
-- category, pending, classifiedItemID, button }
Inventory.slots = {}

local function maxBag()
    return ns.Compat.MaxBag()
end

local function keyringBag()
    return ns.Compat.KeyringBag()
end

-- True for a carried bag (0..MaxBag) or the keyring bag when this client has one (FR-019).
local function isTrackedBag(bag)
    if type(bag) ~= "number" then
        return false
    end
    if bag >= 0 and bag <= maxBag() then
        return true
    end
    return bag == keyringBag()
end

-- Bag IDs in display order: carried bags ascending, then the keyring (specialty slots, last).
local function orderedBags()
    local out = {}
    for bag = 0, maxBag() do
        out[#out + 1] = bag
    end
    local keyring = keyringBag()
    if keyring ~= nil then
        out[#out + 1] = keyring
    end
    return out
end

-- Sets rec.category / rec.pending from rec.facts via ns.Classifier. While the slot is locked
-- (mid-drag) the previous category is kept, unless there is none or it belongs to a different
-- item (rec.classifiedItemID), so an occupied slot is never left uncategorised or mislabelled.
-- Returns true when the category changed.
local function classify(rec)
    local old = rec.category
    local facts = rec.facts
    if facts == nil then
        rec.category = nil
        rec.pending = false
        rec.classifiedItemID = nil
        return old ~= nil
    end
    if facts.locked and old ~= nil and rec.classifiedItemID == facts.itemID then
        return false
    end
    local category, pending = ns.Classifier.Classify(facts)
    rec.category = category
    rec.pending = pending and true or false
    rec.classifiedItemID = facts.itemID
    return category ~= old
end

-- Re-reads one bag through ns.Compat. Specialty is re-derived on every scan so a swapped bag is
-- picked up; records past the bag's current size are dropped. Records are reused so a pooled
-- button stays attached to its (bag, slot).
function Inventory.ScanBag(bag)
    if not isTrackedBag(bag) then
        return
    end
    local compat = ns.Compat
    local size = compat.GetNumSlots(bag)
    -- The keyring reports family 0 on this client but is always a specialty bag (R14).
    local isKeyring = bag == keyringBag()
    -- family: the bag's family bit mask, 0 for general-purpose bags and the keyring (003).
    local family = isKeyring and 0 or (compat.GetBagFamily(bag) or 0)
    -- The reagent bag reports family 0 too, but takes reagents only: a specialty bag (003 S4).
    local reagentBag = not isKeyring and type(compat.IsReagentBag) == "function"
        and compat.IsReagentBag(bag) == true
    local specialty = isKeyring or family ~= 0 or reagentBag
    -- 006: what sort of specialty bag it is, for display; nil for ordinary bags and the keyring.
    local bagKind = nil
    if specialty and not isKeyring then
        bagKind = ns.BagKinds.KindOf(family, reagentBag)
    end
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
        rec.family = family
        rec.keyring = isKeyring
        rec.reagentBag = reagentBag
        rec.bagKind = bagKind
        rec.facts = compat.GetSlotFacts(bag, slot)
        classify(rec)
    end
    for slot = #list, size + 1, -1 do
        list[slot] = nil
    end
end

function Inventory.ScanAll()
    for _, bag in ipairs(orderedBags()) do
        Inventory.ScanBag(bag)
    end
end

-- All BagSlot records as a flat list in bag order (carried bags ascending, then the keyring),
-- slot ascending within a bag: the input for ns.Layout.Group.
function Inventory:OrderedSlots()
    local out = {}
    for _, bag in ipairs(orderedBags()) do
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
    for _, bag in ipairs(orderedBags()) do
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
-- Entry point for Core's PLAYER_LOGIN step list (wired in T025): ns.Inventory.RegisterEvents().
-- Handlers never touch secure frames; the only UI calls are ns.UI:Refresh / ns.UI:RefreshButtons and,
-- from a flush in combat, ns.UI:RefreshContents (textures and text only). All are nil-safe here
-- because ns.UI is loaded later (and decides itself about combat).

Inventory.dirty = {}           -- set: dirty[bag] = true
Inventory.pendingDirty = nil   -- dirty set held back while in combat
Inventory.layoutPending = false
Inventory.useFallbackFlush = false
Inventory.flushScheduled = false

local function markDirty(bag)
    if isTrackedBag(bag) then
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

-- Asks for a re-layout of the given dirty set; in combat it is held until PLAYER_REGEN_ENABLED,
-- or until the window is laid out some other way (OnLaidOut).
local function requestRefresh(dirty)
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

-- The window has just been laid out: that answers every held request (008 research R12).
function Inventory.OnLaidOut()
    Inventory.layoutPending = false
    Inventory.pendingDirty = nil
end

local function callRefreshButtons(affected)
    local UI = ns.UI
    if UI and UI.RefreshButtons and #affected > 0 then
        UI:RefreshButtons(affected)
    end
end

-- Rescans the dirty bags and asks the UI for one re-layout. In combat the rescan still happens
-- (it only reads data) but the re-layout is deferred to PLAYER_REGEN_ENABLED; until then the UI
-- only updates the slots where they are (008 research R11).
function Inventory.Flush()
    Inventory.flushScheduled = false
    local dirty = Inventory.dirty
    -- A bag that was removed or added is not always named by BAG_UPDATE (seen with the reagent
    -- bag), so a changed size also marks it.
    for _, bag in ipairs(orderedBags()) do
        local list = Inventory.slots[bag]
        if ns.Compat.GetNumSlots(bag) ~= (list and #list or 0) then
            dirty[bag] = true
        end
    end
    if next(dirty) == nil then
        return
    end
    Inventory.dirty = {}
    for bag in pairs(dirty) do
        Inventory.ScanBag(bag)
    end
    requestRefresh(dirty)
    -- 008: the held request reaches no button, so ask for the contents here; the other callers of
    -- requestRefresh redraw their slots themselves.
    local UI = ns.UI
    if inCombat() and UI and UI.RefreshContents then
        UI:RefreshContents()
    end
    -- 003: the sorter plans its next move from this fresh scan (nil-safe; without an active run it
    -- plans nothing).
    local sorter = ns.Sorter
    if sorter and sorter.OnBagsSettled then
        sorter.OnBagsSettled()
    end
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
        for _, b in ipairs(orderedBags()) do
            local list = Inventory.slots[b]
            for s = 1, list and #list or 0 do
                one(b, s)
            end
        end
    end
    return affected
end

-- FR-011: item data arrived; re-read the slots holding that item that are pending or have no
-- quality yet. Every re-read slot is redrawn, in combat too (textures only: its quality may show
-- now, 005 research R7); a re-layout is asked for only when a category changed.
function Inventory.OnItemInfo(itemID)
    local changed
    local reread = {}
    for _, bag in ipairs(orderedBags()) do
        local list = Inventory.slots[bag]
        for s = 1, list and #list or 0 do
            local rec = list[s]
            local facts = rec.facts
            if facts and facts.itemID == itemID and (rec.pending or facts.quality == nil) then
                rec.facts = ns.Compat.GetSlotFacts(bag, s)
                reread[#reread + 1] = rec
                if classify(rec) then
                    changed = changed or {}
                    changed[bag] = true
                end
            end
        end
    end
    callRefreshButtons(reread)
    if changed then
        requestRefresh(changed)
    end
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
        local slot = event == "ITEM_LOCK_CHANGED" and arg2 or nil
        local affected = rereadSlots(arg1, slot)
        if event == "ITEM_LOCK_CHANGED" then
            -- Re-classify; a locked slot keeps its category (see classify), so only an unlock
            -- (or a slot with no valid category yet) can change anything here.
            local changed
            for _, rec in ipairs(affected) do
                if classify(rec) then
                    changed = changed or {}
                    changed[rec.bag] = true
                end
            end
            if changed then
                requestRefresh(changed)
            end
        end
        callRefreshButtons(affected)
        if event == "ITEM_LOCK_CHANGED" then
            -- 003: after the slot was re-read; arg2 is nil for equipped gear.
            local sorter = ns.Sorter
            if sorter and sorter.OnLockChanged then
                sorter.OnLockChanged(arg1, arg2)
            end
        end
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        Inventory.OnItemInfo(arg1)
    elseif event == "QUEST_ACCEPTED" or event == "QUEST_REMOVED" then
        -- Quest flags changed: rescan every bag through the normal flush path.
        for _, bag in ipairs(orderedBags()) do
            markDirty(bag)
        end
        Inventory.Flush()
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

function Inventory.RegisterEvents()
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
    -- Optional events: skip any this client rejects.
    for _, event in ipairs({ "GET_ITEM_INFO_RECEIVED", "QUEST_ACCEPTED", "QUEST_REMOVED" }) do
        pcall(eventFrame.RegisterEvent, eventFrame, event)
    end
end
