-- Empty: the move planner and the job of an emptying (008), the run that moves one bag's items
-- into the other carried bags. The run itself is ns.Sort's.
-- Pure logic: no WoW API calls. See specs/008-shift-right-click-empty-bag/contracts/empty-bag.md
-- § ns.Empty, data-model.md (§ Clicked bag and destinations, § EmptyMove, § Job), research R4, R5.
-- The planner keeps no state between calls: every move is planned from the slots it is given.
local _, ns = ...

local Empty = {}
ns.Empty = Empty

-- The step limit of an emptying, times the sortable slots (research R4).
Empty.STEP_FACTOR = 12

local function isRecord(slot)
    return type(slot) == "table" and type(slot.bag) == "number" and type(slot.slot) == "number"
end

local function countOf(facts)
    return type(facts.count) == "number" and facts.count or 1
end

-- Occupied and all slots of `bag`; a total of 0 means there is no bag in that slot.
function Empty.Count(slots, bag)
    local occupied, total = 0, 0
    if type(slots) == "table" then
        for i = 1, #slots do
            local slot = slots[i]
            if type(slot) == "table" and slot.bag == bag then
                total = total + 1
                if type(slot.facts) == "table" then
                    occupied = occupied + 1
                end
            end
        end
    end
    return occupied, total
end

-- The number of slots of `bag` when it is an ordinary bag with no item in it; nil when it holds an
-- item, is a specialty bag or the keyring, or is not there (research R13).
function Empty.EmptySize(slots, bag)
    if type(bag) ~= "number" then
        return nil
    end
    local occupied, total = Empty.Count(slots, bag)
    if occupied > 0 or total == 0 then
        return nil
    end
    for i = 1, #slots do
        local slot = slots[i]
        if type(slot) == "table" and slot.bag == bag
            and (slot.specialty == true or slot.keyring == true) then
            return nil
        end
    end
    return total
end

-- Planner (research R4) ---------------------------------------------------------------------------

-- The clicked bag's occupied slots and the slots of the other carried bags, both in list order,
-- and whether one of those other bags asks for an item's family.
local function split(slots, bag)
    local sources, destinations, familyMatters = {}, {}, false
    for i = 1, #slots do
        local slot = slots[i]
        if isRecord(slot) then
            if slot.bag == bag then
                if type(slot.facts) == "table" then
                    sources[#sources + 1] = slot
                end
            elseif slot.keyring ~= true then
                destinations[#destinations + 1] = slot
                if type(slot.family) == "number" and slot.family ~= 0 then
                    familyMatters = true
                end
            end
        end
    end
    return sources, destinations, familyMatters
end

-- Does the specialty bag of `slot` take the item?
local function takes(slot, facts)
    -- A reagent bag has no family on the client; it takes what the client flags as a reagent.
    if slot.reagentBag == true then
        return facts.isReagent == true
    end
    return ns.Sort.Accepts(slot.family, facts.itemFamily)
end

-- The destination of one source, and the kind of move: a partial stack of the same item, else a
-- free slot in a specialty bag that takes it, else a free slot in an ordinary bag. Within a step
-- the first in bag order, except that the backpack's free slots come after all other ordinary ones.
local function destinationOf(destinations, facts, refused)
    local function open(slot, kind)
        return not (refused and refused[Empty.RefusedKey(facts.itemID, slot.bag, kind)])
    end

    for i = 1, #destinations do
        local slot = destinations[i]
        local there = slot.facts
        if type(there) == "table" and there.itemID == facts.itemID and countOf(there) < facts.maxStack
            and open(slot, "merge") then
            return slot, "merge"
        end
    end
    local ordinary, backpack
    for i = 1, #destinations do
        local slot = destinations[i]
        if slot.facts == nil and open(slot, "free") then
            if slot.specialty ~= true then
                if slot.bag == 0 then
                    backpack = backpack or slot
                else
                    ordinary = ordinary or slot
                end
            elseif takes(slot, facts) then
                return slot, "free"
            end
        end
    end
    local free = ordinary or backpack
    if free then
        return free, "free"
    end
    return nil
end

-- moves: {} or one EmptyMove. reason: nil, "NOT_READY" or "LOCKED".
-- refused (optional): set keyed by Empty.RefusedKey. knowsFamily: the client reports item
-- families; when it does not, a missing family means no specialty bag takes the item.
function Empty.NextMoves(slots, bag, refused, knowsFamily)
    local moves = {}
    if type(slots) ~= "table" or type(bag) ~= "number" then
        return moves, nil
    end
    if type(refused) ~= "table" then
        refused = nil
    end
    local sources, destinations, familyMatters = split(slots, bag)
    local needsFamily = familyMatters and knowsFamily and true or false
    for i = 1, #sources do
        local facts = sources[i].facts
        if facts.itemID == nil or type(facts.maxStack) ~= "number"
            or (needsFamily and type(facts.itemFamily) ~= "number") then
            return moves, "NOT_READY"
        end
    end
    for i = 1, #sources do
        local from = sources[i]
        local facts = from.facts
        local to, kind = destinationOf(destinations, facts, refused)
        if to then
            if facts.locked == true or (to.facts and to.facts.locked == true) then
                return moves, "LOCKED"
            end
            local count = countOf(facts)
            local toCount = to.facts and countOf(to.facts) or 0
            moves[1] = {
                kind = kind,
                fromBag = from.bag,
                fromSlot = from.slot,
                toBag = to.bag,
                toSlot = to.slot,
                itemID = facts.itemID,
                count = count,
                toCount = toCount,
                moved = math.min(count, facts.maxStack - toCount),
            }
            break
        end
    end
    return moves, nil
end

-- Key of an (item, destination bag, kind of move) in a run's refused set.
function Empty.RefusedKey(itemID, bag, kind)
    return tostring(itemID) .. ":" .. tostring(bag) .. ":" .. tostring(kind)
end

-- Outcome (research R5) ---------------------------------------------------------------------------

local function findSlot(slots, bag, index)
    for i = 1, #slots do
        local slot = slots[i]
        if type(slot) == "table" and slot.bag == bag and slot.slot == index then
            return slot
        end
    end
    return nil
end

-- Does the slot hold `count` of the item? A count of 0 means: is it empty?
local function holds(slot, itemID, count)
    local facts = slot.facts
    if type(facts) ~= "table" then
        return count == 0
    end
    return count > 0 and facts.itemID == itemID and countOf(facts) == count
end

-- How a settled, unlocked move went: "done", "unchanged", "partial" (one record is not re-read
-- yet), "refused" (the two stacks traded places) or "changed" (something else happened).
function Empty.Outcome(slots, move)
    if type(slots) ~= "table" or type(move) ~= "table" or type(move.count) ~= "number"
        or type(move.toCount) ~= "number" or type(move.moved) ~= "number" then
        return "changed"
    end
    local from = findSlot(slots, move.fromBag, move.fromSlot)
    local to = findSlot(slots, move.toBag, move.toSlot)
    if not from or not to then
        return "changed"
    end
    local id, count, toCount = move.itemID, move.count, move.toCount
    local fromDone = holds(from, id, count - move.moved)
    local toDone = holds(to, id, toCount + move.moved)
    local fromBefore = holds(from, id, count)
    local toBefore = holds(to, id, toCount)
    -- The order matters: a full stack that traded places reads as done, and a trade of equal
    -- counts as unchanged.
    if fromDone and toDone then
        return "done"
    end
    if fromBefore and toBefore then
        return "unchanged"
    end
    if (fromDone and toBefore) or (fromBefore and toDone) then
        return "partial"
    end
    if toCount > 0 and holds(from, id, toCount) and holds(to, id, count) then
        return "refused"
    end
    return "changed"
end

-- What makes a run of ns.Sort an emptying of `bag` (data-model.md § Job). The run calls the
-- functions with a dot.
function Empty.NewJob(bag, knowsFamily)
    return {
        bag = bag,
        stepFactor = Empty.STEP_FACTOR,
        NextMoves = function(slots, refused)
            return Empty.NextMoves(slots, bag, refused, knowsFamily)
        end,
        Outcome = Empty.Outcome,
        RefusedKey = function(move)
            if type(move) ~= "table" then
                move = {}
            end
            return Empty.RefusedKey(move.itemID, move.toBag, move.kind)
        end,
    }
end
