-- Sort: the sort order, the move planner and the run state machine of the sort button (003).
-- Pure logic: no WoW API calls. See specs/003-sort-bags-button/contracts/sort.md § ns.Sort,
-- data-model.md (§ Sortable slot and regions, § Sort order, § Move, § Sort run), research R3, R4.
-- The planner keeps no state between calls: every move is planned from the slots it is given.
local _, ns = ...

local Sort = {}
ns.Sort = Sort

-- Most moves issued per settled update. Raised only after the in-game measurement and gate G9
-- (research R8); never above 8 (spec FR-010).
Sort.BATCH = 1

function Sort.Sortable(slot)
    return type(slot) == "table" and slot.keyring ~= true
end

-- Sort order (data-model.md § Sort order) -------------------------------------------------------

local function pinnedRank(itemID)
    local list = ns.Layout and ns.Layout.PINNED_ITEMS
    if type(list) == "table" then
        for i = 1, #list do
            if list[i] == itemID then
                return i
            end
        end
    end
    return math.huge
end

-- Display order of a category key; an unknown or missing key counts as MISC.
local function categoryOrder(key)
    local byKey = ns.Categories and ns.Categories.byKey
    if type(byKey) ~= "table" then
        return 0
    end
    local def = byKey[key] or byKey.MISC
    return def and def.order or 0
end

-- Compares the contents of two occupied slots by components 1-2 of the key. `aSlot` / `bSlot`
-- are BagSlot records. Returns a negative number when a sorts first, a positive one when b
-- does, 0 on a tie.
local function compareContent(aSlot, aID, bSlot, bID)
    local ra, rb = pinnedRank(aID), pinnedRank(bID)
    if ra ~= rb then
        return ra < rb and -1 or 1
    end
    local ca, cb = categoryOrder(aSlot.category), categoryOrder(bSlot.category)
    if ca ~= cb then
        return ca < cb and -1 or 1
    end
    return 0
end

local function num(v)
    return type(v) == "number" and v or 0
end

function Sort.Less(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then
        return false
    end
    local fa, fb = a.facts, b.facts
    if type(fa) ~= "table" or type(fb) ~= "table" then
        -- Not part of the contract (both are occupied there): an occupied slot before an empty one.
        return type(fa) == "table" and type(fb) ~= "table"
    end
    local c = compareContent(a, fa.itemID, b, fb.itemID)
    if c ~= 0 then
        return c < 0
    end
    -- Component 8: bag order, only to make the order total.
    local ba, bb = num(a.bag), num(b.bag)
    if ba ~= bb then
        return ba < bb
    end
    return num(a.slot) < num(b.slot)
end

-- Planner (data-model.md § Sortable slot and regions, § Move) ------------------------------------
-- Working data of one NextMoves call:
--   region = { entries = { entry, ... }, specialty = boolean, bag = number, family = number }
--   entry  = { slot = BagSlot, item = item or nil, locked = boolean }
--   item   = { id, count, max, src = the BagSlot it was read from, pos }
-- Planned moves are applied to this copy only (never to the caller's slots), so a batch of
-- several moves is planned from the state the earlier moves of the batch will leave.

local function isReady(facts)
    return type(facts.quality) == "number" and type(facts.classID) == "number"
        and type(facts.subclassID) == "number" and type(facts.maxStack) == "number"
end

-- Returns regions (general region first, then one per specialty bag in bag order) and whether
-- an occupied sortable slot is not ready.
local function build(slots)
    local general = { entries = {}, specialty = false }
    local regions, byBag = { general }, {}
    local notReady = false
    for i = 1, #slots do
        local slot = slots[i]
        if Sort.Sortable(slot) then
            local region = general
            if slot.specialty == true then
                local bagKey = slot.bag ~= nil and slot.bag or "?"
                region = byBag[bagKey]
                if not region then
                    region = { entries = {}, specialty = true, bag = slot.bag, family = slot.family }
                    byBag[bagKey] = region
                    regions[#regions + 1] = region
                end
            end
            local entry = { slot = slot, region = region, locked = false }
            local facts = slot.facts
            if type(facts) == "table" then
                if not isReady(facts) then
                    notReady = true
                end
                entry.locked = facts.locked == true
                entry.item = {
                    id = facts.itemID,
                    count = type(facts.count) == "number" and facts.count or 1,
                    max = facts.maxStack,
                    src = slot,
                }
            end
            region.entries[#region.entries + 1] = entry
        end
    end
    return regions, notReady
end

local function sameContent(a, b)
    if a == nil or b == nil then
        return a == nil and b == nil
    end
    return a.id == b.id and a.count == b.count
end

local function itemBefore(a, b)
    local c = compareContent(a.src, a.id, b.src, b.id)
    if c ~= 0 then
        return c < 0
    end
    return a.pos < b.pos
end

-- The region's items in target order (empty slots follow). Cached until the region's set of
-- contents changes.
local function targetOf(region)
    local target = region.target
    if target then
        return target
    end
    target = {}
    local entries = region.entries
    for i = 1, #entries do
        local item = entries[i].item
        if item then
            item.pos = i
            target[#target + 1] = item
        end
    end
    table.sort(target, itemBefore)
    region.target = target
    return target
end

-- Place: the first slot whose content differs from its target takes it from the first later
-- slot that holds it. Slots already used by this batch are skipped.
local function findPlace(region, used)
    local entries = region.entries
    local target = targetOf(region)
    for i = 1, #entries do
        local to = entries[i]
        local want = target[i]
        if want ~= nil and not used[to] and not sameContent(to.item, want) then
            for j = i + 1, #entries do
                local from = entries[j]
                if sameContent(from.item, want) then
                    if not used[from] then
                        return from, to, "place"
                    end
                    break
                end
            end
        end
    end
    return nil
end

local function planOne(regions, used)
    for r = 1, #regions do
        local from, to, kind = findPlace(regions[r], used)
        if from then
            return from, to, kind
        end
    end
    return nil
end

-- What the game does with "pick up `from`, then pick up `to`": the same item with room on the
-- destination stack is merged (the rest stays in the source slot, gate G6), anything else is
-- an exchange.
local function applyMove(from, to)
    local a, b = from.item, to.item
    if b ~= nil and a.id == b.id and b.count < b.max then
        local n = math.min(a.count, b.max - b.count)
        b.count = b.count + n
        a.count = a.count - n
        if a.count == 0 then
            from.item = nil
        end
    else
        from.item, to.item = b, a
    end
end

function Sort.NextMoves(slots, maxMoves)
    local moves = {}
    if type(slots) ~= "table" then
        return moves, nil
    end
    local limit = type(maxMoves) == "number" and maxMoves >= 1 and math.floor(maxMoves) or 1
    local regions, notReady = build(slots)
    if notReady then
        return moves, "NOT_READY"
    end
    local used = {}
    while #moves < limit do
        local from, to, kind = planOne(regions, used)
        if not from then
            break
        end
        if from.locked or to.locked then
            if #moves == 0 then
                return moves, "LOCKED"
            end
            break
        end
        moves[#moves + 1] = {
            kind = kind,
            fromBag = from.slot.bag,
            fromSlot = from.slot.slot,
            toBag = to.slot.bag,
            toSlot = to.slot.slot,
        }
        used[from], used[to] = true, true
        applyMove(from, to)
        from.region.target, to.region.target = nil, nil
    end
    return moves, nil
end
