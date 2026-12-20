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

-- Merge inside one region: an item with two or more partial stacks (count < maxStack) gets
-- its smallest stack moved onto its largest; on equal counts the later one in bag order moves.
-- Returns from, to, or nil and whether a merge exists that needs a slot this batch already uses.
local function findMerge(region, used)
    local entries = region.entries
    local order, byID = {}, {}
    for i = 1, #entries do
        local entry = entries[i]
        local item = entry.item
        if item and item.id ~= nil and item.count < item.max then
            local found = byID[item.id]
            if not found then
                found = { n = 0 }
                byID[item.id] = found
                order[#order + 1] = found
            end
            found.n = found.n + 1
            if not found.to or item.count > found.to.item.count then
                found.to = entry -- the largest; the earliest of equals
            end
            if not found.from or item.count <= found.from.item.count then
                found.from = entry -- the smallest; the latest of equals
            end
        end
    end
    local blocked = false
    for i = 1, #order do
        local found = order[i]
        if found.n >= 2 then
            if used[found.from] or used[found.to] then
                blocked = true
            else
                return found.from, found.to, false
            end
        end
    end
    return nil, nil, blocked
end

-- The next move in planning order: merges, then places (general region first, then each
-- specialty bag in bag order). While a merge still waits for a slot of this batch, nothing
-- later in the order is planned.
local function planOne(regions, used)
    local blocked = false
    for r = 1, #regions do
        local from, to, waits = findMerge(regions[r], used)
        if from then
            return from, to, "merge"
        end
        blocked = blocked or waits
    end
    if blocked then
        return nil
    end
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

-- Run state machine (data-model.md § Sort run) ---------------------------------------------------
-- Pure: the caller (ns.Sorter) performs the returned action.

local Run = {}
Run.__index = Run

function Sort.NewRun()
    return setmetatable({
        state = "IDLE",
        moves = {},        -- the batch being waited on; empty while waiting for a lock
        batchKeys = {},    -- set of slotKey() for the batch's slots
        settled = false,   -- a bag flush has been seen since the batch was issued
        beforeID = {},     -- content of every sortable slot when the batch was issued,
        beforeCount = {},  -- in slot-list order (0 = empty)
        recorded = 0,
        steps = 0,         -- moves issued in this run
        limit = 0,         -- 3 x the sortable slots at the start
        token = 0,
    }, Run)
end

local function slotKey(bag, slot)
    return tostring(bag) .. ":" .. tostring(slot)
end

local function startCheck(env)
    if type(env) ~= "table" or not env.canMove then
        return "UNAVAILABLE"
    end
    if env.inCombat then
        return "COMBAT"
    end
    if env.cursorBusy then
        return "CURSOR"
    end
    if not env.windowShown then
        return "WINDOW"
    end
    return nil
end

local function eachSortable(slots)
    local i, n = 0, 0
    return function()
        while type(slots) == "table" and i < #slots do
            i = i + 1
            local slot = slots[i]
            if Sort.Sortable(slot) then
                n = n + 1
                return n, slot
            end
        end
        return nil
    end
end

local function contentOf(slot)
    local facts = slot.facts
    if type(facts) ~= "table" then
        return 0, 0
    end
    return facts.itemID or 0, type(facts.count) == "number" and facts.count or 1
end

-- Remembers the batch and the content of every sortable slot (research R15).
local function record(self, slots, moves)
    self.moves = moves
    self.settled = false
    local keys = self.batchKeys
    for key in pairs(keys) do
        keys[key] = nil
    end
    for i = 1, #moves do
        local move = moves[i]
        keys[slotKey(move.fromBag, move.fromSlot)] = true
        keys[slotKey(move.toBag, move.toSlot)] = true
    end
    local ids, counts = self.beforeID, self.beforeCount
    local n = 0
    for index, slot in eachSortable(slots) do
        n = index
        ids[n], counts[n] = contentOf(slot)
    end
    for i = n + 1, #ids do
        ids[i], counts[i] = nil, nil
    end
    self.recorded = n
end

-- IDLE, with nothing kept from the run.
local function reset(self)
    self.state = "IDLE"
    self.moves = {}
    self.settled = false
    self.token = self.token + 1
end

local function stop(self, reason)
    reset(self)
    return { type = "stop", reason = reason }
end

-- Step 6 of the common step: ask the planner and turn its answer into an action.
local function plan(self, slots)
    local moves, reason = Sort.NextMoves(slots, Sort.BATCH)
    if reason == "NOT_READY" then
        return stop(self, "NOT_READY")
    end
    if reason == "LOCKED" then
        -- Wait with an empty batch; planned again at the next unlock or flush. `locked` tells
        -- the caller to arm its watchdog, once per wait.
        local entering = self.state ~= "WAITING" or #self.moves > 0
        self.state = "WAITING"
        record(self, slots, {})
        if entering then
            self.token = self.token + 1
            return { type = "wait", locked = true }
        end
        return { type = "wait" }
    end
    if #moves == 0 then
        reset(self)
        return { type = "done" }
    end
    self.state = "WAITING"
    record(self, slots, moves)
    self.steps = self.steps + #moves
    self.token = self.token + 1
    return { type = "move", moves = moves }
end

-- One pass over the sortable slots: is a slot of the batch locked, did a slot of the batch
-- change, did any other slot change (compared with the content recorded for the batch).
local function inspect(self, slots)
    local keys, ids, counts = self.batchKeys, self.beforeID, self.beforeCount
    local locked, inside, outside = false, false, false
    local n = 0
    for index, slot in eachSortable(slots) do
        n = index
        local id, count = contentOf(slot)
        local differs = id ~= ids[n] or count ~= counts[n]
        if keys[slotKey(slot.bag, slot.slot)] then
            if differs then
                inside = true
            end
            if type(slot.facts) == "table" and slot.facts.locked == true then
                locked = true
            end
        elseif differs then
            outside = true
        end
    end
    if n ~= self.recorded then
        outside = true
    end
    return locked, inside, outside
end

-- The common step of OnSettled and OnLock (contracts/sort.md § ns.Sort, steps 1-6).
local function step(self, slots, env)
    local reason = startCheck(env)
    if reason then
        return stop(self, reason)
    end
    local out = #self.moves > 0
    local locked, inside, outside = inspect(self, slots)
    if out and (not self.settled or locked) then
        return { type = "wait" }
    end
    if outside then
        return stop(self, "CHANGED")
    end
    if out and not inside then
        return stop(self, "STUCK")
    end
    if self.steps >= self.limit then
        return stop(self, "STUCK")
    end
    return plan(self, slots)
end

function Run:Start(slots, env)
    if self.state == "WAITING" then
        return self:Stop("CANCELLED")
    end
    reset(self)
    self.steps = 0
    local reason = startCheck(env)
    if reason then
        return { type = "stop", reason = reason }
    end
    local sortable = 0
    for index in eachSortable(slots) do
        sortable = index
    end
    self.limit = 3 * sortable
    return plan(self, slots)
end

function Run:OnSettled(slots, env)
    if self.state ~= "WAITING" then
        return { type = "wait" }
    end
    self.settled = true
    return step(self, slots, env)
end

function Run:OnLock(slots, env, bag, slot, locked)
    if self.state ~= "WAITING" then
        return { type = "wait" }
    end
    -- A lock without a bag slot is equipped gear; a new lock outside the batch is the player.
    if slot == nil or (locked == true and not self.batchKeys[slotKey(bag, slot)]) then
        return stop(self, "PLAYER")
    end
    return step(self, slots, env)
end

-- The caller's pickup pair for a move was refused and the item is back in its slot: the run
-- cannot go on (research R13).
function Run:OnRefused()
    if self.state ~= "WAITING" then
        return { type = "wait" }
    end
    return stop(self, "STUCK")
end

function Run:Stop(reason)
    if self.state ~= "WAITING" then
        return { type = "wait" }
    end
    return stop(self, reason)
end

function Run:IsActive()
    return self.state == "WAITING"
end
