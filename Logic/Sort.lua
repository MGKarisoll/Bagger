-- Sort: the sort order, the move planner and the run state machine of the sort button (003).
-- Pure logic: no WoW API calls. See specs/003-sort-bags-button/contracts/sort.md § ns.Sort,
-- data-model.md (§ Sortable slot and regions, § Sort order, § Move, § Sort run), research R3, R4.
-- The run can also carry a job, which makes it an emptying (008): see
-- specs/008-shift-right-click-empty-bag/contracts/empty-bag.md § ns.Sort, data-model.md § Run, § Job.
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

-- True when both families are numbers that share a bit: the bag takes the item. Plain
-- arithmetic, because Lua 5.1 has no bit operators and Logic/ may not use the client's library.
function Sort.Accepts(bagFamily, itemFamily)
    if type(bagFamily) ~= "number" or type(itemFamily) ~= "number" then
        return false
    end
    local a, b = math.floor(bagFamily), math.floor(itemFamily)
    while a > 0 and b > 0 do
        if a % 2 == 1 and b % 2 == 1 then
            return true
        end
        a, b = (a - a % 2) / 2, (b - b % 2) / 2
    end
    return false
end

-- Key of a (item, destination bag) pair in a run's refused set.
function Sort.RefusedKey(itemID, bag)
    return tostring(itemID) .. ":" .. tostring(bag)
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

local function num(v)
    return type(v) == "number" and v or 0
end

-- Compares the contents of two occupied slots by components 1-7 of the key, by numbers only
-- (no name, link text or localized string: spec FR-007a). `aSlot` / `bSlot` are the BagSlot
-- records the contents were read from; the counts are passed in because the planner works on
-- its own copy of them. Returns a negative number when a sorts first, a positive one when b
-- does, 0 on a tie (the two then hold the same content).
local function compareContent(aSlot, aID, aCount, bSlot, bID, bCount)
    -- 1: pinned rank.
    local ra, rb = pinnedRank(aID), pinnedRank(bID)
    if ra ~= rb then
        return ra < rb and -1 or 1
    end
    -- Copies of one pinned item skip components 2-6 (FR-007c): only the stack size is left.
    if ra == math.huge then
        -- 2: category display order.
        local ca, cb = categoryOrder(aSlot.category), categoryOrder(bSlot.category)
        if ca ~= cb then
            return ca < cb and -1 or 1
        end
        local fa, fb = aSlot.facts, bSlot.facts
        -- 3: quality, higher first.
        local qa, qb = num(fa.quality), num(fb.quality)
        if qa ~= qb then
            return qa > qb and -1 or 1
        end
        -- 4, 5: class ID, then subclass ID, ascending.
        local ka, kb = num(fa.classID), num(fb.classID)
        if ka ~= kb then
            return ka < kb and -1 or 1
        end
        ka, kb = num(fa.subclassID), num(fb.subclassID)
        if ka ~= kb then
            return ka < kb and -1 or 1
        end
        -- 6: item ID, ascending.
        ka, kb = num(aID), num(bID)
        if ka ~= kb then
            return ka < kb and -1 or 1
        end
    end
    -- 7: count, larger first.
    local na, nb = num(aCount), num(bCount)
    if na ~= nb then
        return na > nb and -1 or 1
    end
    return 0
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
    local c = compareContent(a, fa.itemID, fa.count, b, fb.itemID, fb.count)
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
--   region = { entries = { entry, ... }, specialty = boolean, bag = number, family = number,
--              reagent = boolean (a reagent bag: takes reagents, whatever its family) }
--   entry  = { slot = BagSlot, item = item or nil, locked = boolean }
--   item   = { id, count, max, family, reagent, src = the BagSlot it was read from, pos }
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
                    region = { entries = {}, specialty = true, bag = slot.bag, family = slot.family,
                        reagent = slot.reagentBag == true }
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
                    family = facts.itemFamily,
                    reagent = facts.isReagent == true,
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
    local c = compareContent(a.src, a.id, a.count, b.src, b.id, b.count)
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

-- May `item` (in the general region) go into the specialty bag of `region`?
local function mayEnter(region, item, refused)
    if region.reagent then
        -- A reagent bag has no family on the client; it takes what the client flags as a reagent.
        if not item.reagent then
            return false
        end
    elseif not Sort.Accepts(region.family, item.family) then
        return false
    end
    return not (refused and refused[Sort.RefusedKey(item.id, region.bag)])
end

-- Merge across regions: a partial stack in the general region goes onto a partial stack of the
-- same item in a specialty bag that takes it, never the other way and never between two
-- specialty bags. Same returns as findMerge.
local function findCrossMerge(regions, used, refused)
    local entries = regions[1].entries
    local blocked = false
    for i = 1, #entries do
        local from = entries[i]
        local item = from.item
        if item and item.id ~= nil and item.count < item.max then
            for r = 2, #regions do
                local region = regions[r]
                if mayEnter(region, item, refused) then
                    local targets = region.entries
                    for j = 1, #targets do
                        local to = targets[j]
                        local other = to.item
                        if other and other.id == item.id and other.count < other.max then
                            if used[from] or used[to] then
                                blocked = true
                            else
                                return from, to, false
                            end
                            break
                        end
                    end
                end
            end
        end
    end
    return nil, nil, blocked
end

-- Stow: the first general-region slot whose item some specialty bag with an empty slot takes
-- goes to the first empty slot of the first such bag in bag order. Same returns as findMerge.
local function findStow(regions, used, refused)
    local entries = regions[1].entries
    for i = 1, #entries do
        local from = entries[i]
        local item = from.item
        if item then
            for r = 2, #regions do
                local region = regions[r]
                if mayEnter(region, item, refused) then
                    local targets = region.entries
                    for j = 1, #targets do
                        local to = targets[j]
                        if to.item == nil then
                            if used[from] or used[to] then
                                return nil, nil, true
                            end
                            return from, to, false
                        end
                    end
                end
            end
        end
    end
    return nil, nil, false
end

-- The next move in planning order: merges, then stows, then places (general region first,
-- then each specialty bag in bag order). While an earlier kind still waits for a slot of this
-- batch, nothing later in the order is planned.
local function planOne(regions, used, refused)
    local from, to, waits
    local blocked = false
    for r = 1, #regions do
        from, to, waits = findMerge(regions[r], used)
        if from then
            return from, to, "merge"
        end
        blocked = blocked or waits
    end
    if blocked then
        return nil
    end
    from, to, waits = findCrossMerge(regions, used, refused)
    if from then
        return from, to, "merge"
    end
    if waits then
        return nil
    end
    from, to, waits = findStow(regions, used, refused)
    if from then
        return from, to, "stow"
    end
    if waits then
        return nil
    end
    for r = 1, #regions do
        from, to = findPlace(regions[r], used)
        if from then
            return from, to, "place"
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

-- refused (optional): set keyed by Sort.RefusedKey(itemID, bag); no stow and no merge across
-- regions is planned for a pair in it.
function Sort.NextMoves(slots, maxMoves, refused)
    local moves = {}
    if type(slots) ~= "table" then
        return moves, nil
    end
    local limit = type(maxMoves) == "number" and maxMoves >= 1 and math.floor(maxMoves) or 1
    local regions, notReady = build(slots)
    if notReady then
        return moves, "NOT_READY"
    end
    if type(refused) ~= "table" then
        refused = nil
    end
    local used = {}
    while #moves < limit do
        local from, to, kind = planOne(regions, used, refused)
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
-- A run without a job is a sort. A job (008) brings its own planner (NextMoves), step factor,
-- judgement of a settled move (Outcome) and refused-set keys (RefusedKey); self.job is set by
-- every Start that begins a run, so no run inherits the one before.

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
        refused = {},      -- refused moves of this run (a sort keeps those into a specialty bag)
        steps = 0,         -- moves issued in this run
        limit = 0,         -- 3 (or job.stepFactor) x the sortable slots at the start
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

-- Asked for a run with a job only: picking up an item while a spell or item effect waits for a
-- target could apply it (008 research R9). nil means the client cannot tell.
local function spellCheck(env)
    if env.spellWaiting == nil then
        return "UNAVAILABLE"
    end
    if env.spellWaiting then
        return "SPELL"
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
    self.refused = {}
    self.token = self.token + 1
end

local function stop(self, reason)
    reset(self)
    return { type = "stop", reason = reason }
end

-- Step 6 of the common step: ask the planner and turn its answer into an action. `dropped`: a
-- refused move has just been dropped from the batch.
local function plan(self, slots, env, dropped)
    local job = self.job
    local moves, reason
    if job then
        moves, reason = job.NextMoves(slots, self.refused)
        -- Before a pickup or a wait; a run with nothing left to move just ends.
        local waiting = (#moves > 0 or reason) and spellCheck(env)
        if waiting then
            return stop(self, waiting)
        end
    else
        moves, reason = Sort.NextMoves(slots, Sort.BATCH, self.refused)
    end
    if reason == "NOT_READY" then
        return stop(self, "NOT_READY")
    end
    if reason == "LOCKED" then
        -- Wait with an empty batch; planned again at the next unlock or flush. `locked` tells
        -- the caller to arm its watchdog, once per wait. With a job, the wait after a dropped
        -- move gets its own (008 FR-010).
        local entering = self.state ~= "WAITING" or #self.moves > 0 or (dropped and job ~= nil)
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

-- Remembers `key` as refused, drops the batch and plans on (steps 1, 5 and 6 of the common step).
local function dropRefused(self, slots, env, key)
    self.refused[key] = true
    self.moves = {} -- the batch is dropped
    local reason = startCheck(env)
    if reason then
        return stop(self, reason)
    end
    if self.steps >= self.limit then
        return stop(self, "STUCK")
    end
    return plan(self, slots, env, true)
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
    local job = self.job
    if out and job then
        -- Step 4 with a job, which issues one move at a time: the job judges it (008 research R5).
        local move = self.moves[1]
        local outcome = job.Outcome(slots, move)
        if outcome == "refused" then
            return dropRefused(self, slots, env, job.RefusedKey(move))
        end
        if outcome == "changed" then
            return stop(self, "CHANGED")
        end
        if outcome ~= "done" then
            return { type = "wait" } -- unchanged or partial: the watchdog decides
        end
    elseif out and not inside then
        return stop(self, "STUCK")
    end
    if self.steps >= self.limit then
        return stop(self, "STUCK")
    end
    return plan(self, slots, env)
end

-- job (optional): what makes the run an emptying; nil starts a sort.
function Run:Start(slots, env, job)
    if self.state == "WAITING" then
        return self:Stop("CANCELLED")
    end
    reset(self)
    self.steps = 0
    self.job = job
    local reason = startCheck(env) or (job and spellCheck(env))
    if reason then
        return { type = "stop", reason = reason }
    end
    local sortable = 0
    for index in eachSortable(slots) do
        sortable = index
    end
    self.limit = (job and job.stepFactor or 3) * sortable
    return plan(self, slots, env)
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

-- Called by the caller's watchdog (008 research R6). Only a run with a job may go on: its move
-- the game left unlocked and unchanged was refused without a word.
function Run:OnTimeout(slots, env)
    if self.state ~= "WAITING" then
        return { type = "wait" }
    end
    local job, move = self.job, self.moves[1]
    if not job or not move then
        return stop(self, "TIMEOUT")
    end
    local reason = startCheck(env)
    if reason then
        return stop(self, reason)
    end
    local locked, _, outside = inspect(self, slots)
    if outside then
        return stop(self, "CHANGED")
    end
    if not locked and job.Outcome(slots, move) == "unchanged" then
        return dropRefused(self, slots, env, job.RefusedKey(move))
    end
    return stop(self, "TIMEOUT")
end

local function findSlot(slots, bag, index)
    if type(slots) ~= "table" then
        return nil
    end
    for i = 1, #slots do
        local slot = slots[i]
        if type(slot) == "table" and slot.bag == bag and slot.slot == index then
            return slot
        end
    end
    return nil
end

-- The refused-set key of a move that went into a specialty bag (a stow, or a merge from the
-- general region onto a stack in a specialty bag); nil for any other move.
local function refusalKey(slots, move)
    if type(move) ~= "table" then
        return nil
    end
    local from = findSlot(slots, move.fromBag, move.fromSlot)
    local to = findSlot(slots, move.toBag, move.toSlot)
    if not from or not to or type(from.facts) ~= "table" then
        return nil
    end
    local into = move.kind == "stow"
        or (move.kind == "merge" and to.specialty == true and from.specialty ~= true)
    if not into then
        return nil
    end
    return Sort.RefusedKey(from.facts.itemID, move.toBag)
end

-- The caller's pickup pair for `move` was refused and the item is back in its slot. A sort
-- remembers a move into a specialty bag as refused and plans on without it; any other refused
-- move ends it (research R10, R13). A run with a job remembers every refused move.
function Run:OnRefused(slots, env, move)
    if self.state ~= "WAITING" then
        return { type = "wait" }
    end
    local key
    if not self.job then
        key = refusalKey(slots, move)
    elseif type(move) == "table" then
        key = self.job.RefusedKey(move)
    end
    if not key then
        return stop(self, "STUCK")
    end
    return dropRefused(self, slots, env, key)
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
