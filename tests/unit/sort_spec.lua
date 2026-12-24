-- Spec for Logic/Sort.lua (003): the sort order, the move planner and the run state machine.
-- See specs/003-sort-bags-button/contracts/sort.md § ns.Sort and data-model.md.
local load = require("tests.helpers.load").load

local function newNS()
    local ns = {}
    load("Logic/Categories.lua", ns)
    load("Logic/Layout.lua", ns)
    load("Logic/Sort.lua", ns)
    return ns
end

-- Item facts as ns.Compat.GetSlotFacts gives them. Defaults: a common, ready, unstackable item.
local function facts(itemID, o)
    o = o or {}
    return {
        itemID = itemID,
        count = o.count or 1,
        quality = o.quality == nil and 1 or o.quality,
        classID = o.classID == nil and 15 or o.classID,
        subclassID = o.subclassID == nil and 0 or o.subclassID,
        maxStack = o.maxStack == nil and 1 or o.maxStack,
        itemFamily = o.itemFamily,
        isReagent = o.isReagent,
        locked = o.locked and true or false,
        link = o.link,
    }
end

-- A BagSlot record. `f` is nil for an empty slot.
local function slot(bag, index, category, f, o)
    o = o or {}
    return {
        bag = bag,
        slot = index,
        category = f and (category or "MISC") or nil,
        facts = f,
        specialty = o.specialty and true or false,
        family = o.family or 0,
        keyring = o.keyring and true or false,
        reagentBag = o.reagentBag and true or false,
    }
end

describe("Sort basics", function()
    local ns, Sort

    before_each(function()
        ns = newNS()
        Sort = ns.Sort
    end)

    it("BATCH is 1", function()
        assert.equal(1, Sort.BATCH)
    end)

    describe("Sortable", function()
        it("is false only for keyring == true", function()
            assert.is_true(Sort.Sortable(slot(0, 1)))
            assert.is_true(Sort.Sortable(slot(1, 1, "MISC", facts(5))))
            assert.is_true(Sort.Sortable(slot(2, 1, nil, nil, { specialty = true, family = 4 })))
            assert.is_true(Sort.Sortable({ bag = 0, slot = 1 }))
            assert.is_false(Sort.Sortable(slot(-1, 1, nil, nil, { keyring = true, specialty = true })))
            assert.is_false(Sort.Sortable(slot(-1, 2, "MISC", facts(9), { keyring = true })))
        end)
    end)

    describe("Less (pinned, category, bag order)", function()
        it("puts pinned items first", function()
            local hearth = slot(0, 5, "MISC", facts(6948))
            local quest = slot(0, 1, "QUEST", facts(10))
            assert.is_true(Sort.Less(hearth, quest))
            assert.is_false(Sort.Less(quest, hearth))
        end)

        it("orders pinned items by their place in ns.Layout.PINNED_ITEMS", function()
            ns.Layout.PINNED_ITEMS = { 6948, 777, 555 }
            local a = slot(0, 9, "JUNK", facts(6948))
            local b = slot(0, 2, "QUEST", facts(777))
            local c = slot(0, 1, "QUEST", facts(555))
            assert.is_true(Sort.Less(a, b))
            assert.is_true(Sort.Less(b, c))
            assert.is_true(Sort.Less(a, c))
            assert.is_false(Sort.Less(c, b))
        end)

        it("follows the ns.Categories display order", function()
            local order = { "QUEST", "EQUIPMENT", "CONSUMABLE", "CRAFTING", "MISC", "JUNK" }
            for i = 1, #order - 1 do
                -- The earlier category sits later in the bags, so bag order cannot decide.
                local first = slot(1, 1, order[i], facts(100 + i))
                local second = slot(0, 1, order[i + 1], facts(100 + i))
                assert.is_true(Sort.Less(first, second), order[i] .. " before " .. order[i + 1])
                assert.is_false(Sort.Less(second, first))
            end
        end)

        it("counts an unknown or missing category as MISC", function()
            local unknown = slot(0, 1, "NO_SUCH", facts(1))
            local missing = slot(0, 2, "MISC", facts(1))
            missing.category = nil
            local crafting = slot(0, 3, "CRAFTING", facts(1))
            local junk = slot(0, 4, "JUNK", facts(1))
            assert.is_true(Sort.Less(crafting, unknown))
            assert.is_true(Sort.Less(unknown, junk))
            assert.is_true(Sort.Less(crafting, missing))
            assert.is_true(Sort.Less(missing, junk))
        end)

        it("uses bag order only as the final tie-break", function()
            local a = slot(0, 3, "MISC", facts(1))
            local b = slot(0, 4, "MISC", facts(1))
            local c = slot(1, 1, "MISC", facts(1))
            assert.is_true(Sort.Less(a, b))
            assert.is_true(Sort.Less(b, c))
            assert.is_false(Sort.Less(b, a))
            assert.is_false(Sort.Less(c, a))
            -- A later bag position does not beat an earlier category.
            assert.is_true(Sort.Less(slot(3, 9, "QUEST", facts(1)), a))
        end)

        it("is a strict order: never Less(a, a)", function()
            for _, s in ipairs({ slot(0, 1, "MISC", facts(1)), slot(0, 2, "QUEST", facts(6948)),
                slot(2, 7, "NO_SUCH", facts(3)) }) do
                assert.is_false(Sort.Less(s, s))
            end
        end)
    end)
end)

-- Simulated bags ------------------------------------------------------------------------------

local function find(slots, bag, index)
    for _, s in ipairs(slots) do
        if s.bag == bag and s.slot == index then
            return s
        end
    end
    return nil
end

-- Does what the game does with "pick up from, then pick up to": the same item with room on the
-- destination stack merges (the rest stays behind, gate G6); anything else is an exchange.
local function apply(slots, move)
    local from = find(slots, move.fromBag, move.fromSlot)
    local to = find(slots, move.toBag, move.toSlot)
    assert.is_table(from)
    assert.is_table(to)
    assert.is_table(from.facts, "a move must pick up an item")
    local f, t = from.facts, to.facts
    if t and f.itemID == t.itemID and t.count < t.maxStack then
        local n = math.min(f.count, t.maxStack - t.count)
        t.count = t.count + n
        f.count = f.count - n
        if f.count == 0 then
            from.facts, from.category = nil, nil
        end
    else
        from.facts, to.facts = t, f
        from.category, to.category = to.category, from.category
    end
end

-- Item totals over the sortable slots: totals[itemID] = count.
local function totals(Sort, slots)
    local out = {}
    for _, s in ipairs(slots) do
        if Sort.Sortable(s) and s.facts then
            out[s.facts.itemID] = (out[s.facts.itemID] or 0) + s.facts.count
        end
    end
    return out
end

-- Calls NextMoves and applies its moves until none is left. Returns the number of moves.
-- `onMove(move, slots)` (optional) sees every move before it is applied.
local function sortAll(Sort, slots, batch, refused, onMove)
    local count = 0
    for _ = 1, 10 * #slots + 10 do
        local moves, reason = Sort.NextMoves(slots, batch, refused)
        assert.is_nil(reason)
        if #moves == 0 then
            return count
        end
        assert.is_true(#moves <= (batch or 1))
        for _, move in ipairs(moves) do
            if onMove then onMove(move, slots) end
            apply(slots, move)
            count = count + 1
        end
    end
    error("the sort did not end")
end

-- "bag:slot=itemID" for every slot (0 = empty): the arrangement as one comparable list.
local function arrangement(slots)
    local out = {}
    for i, s in ipairs(slots) do
        out[i] = s.bag .. ":" .. s.slot .. "=" .. (s.facts and (s.facts.itemID .. "x" .. s.facts.count) or "0")
    end
    return out
end

-- Asserts that, in every region, occupied slots precede empty ones and no neighbour pair is
-- out of order.
local function assertInOrder(Sort, slots)
    local last = {}
    for _, s in ipairs(slots) do
        if Sort.Sortable(s) then
            local region = s.specialty and ("bag" .. s.bag) or "general"
            local prev = last[region]
            if prev then
                if s.facts then
                    assert.is_table(prev.facts, "an empty slot precedes an item")
                    assert.is_false(Sort.Less(s, prev), "two neighbours are out of order")
                end
            end
            last[region] = s
        end
    end
end

-- Builds one bag from a list of { category, itemID, opts } (false = empty slot).
local function bag(id, list, o)
    local out = {}
    for i, def in ipairs(list) do
        if def then
            out[i] = slot(id, i, def[1], facts(def[2], def[3]), o)
        else
            out[i] = slot(id, i, nil, nil, o)
        end
    end
    return out
end

local function join(...)
    local out = {}
    for _, list in ipairs({ ... }) do
        for _, s in ipairs(list) do
            out[#out + 1] = s
        end
    end
    return out
end

describe("Sort.NextMoves (place)", function()
    local Sort

    before_each(function()
        Sort = newNS().Sort
    end)

    it("gives {}, nil for sorted bags", function()
        local slots = join(
            bag(0, { { "MISC", 6948 }, { "QUEST", 10 }, { "EQUIPMENT", 20 } }),
            bag(1, { { "JUNK", 30 }, false, false }))
        local moves, reason = Sort.NextMoves(slots)
        assert.same({}, moves)
        assert.is_nil(reason)
    end)

    it("fixes the first wrong slot from the first later slot holding that content", function()
        local slots = bag(0, { { "QUEST", 10 }, { "JUNK", 30 }, { "EQUIPMENT", 20 }, { "EQUIPMENT", 20 } })
        local moves, reason = Sort.NextMoves(slots)
        assert.is_nil(reason)
        assert.same({ { kind = "place", fromBag = 0, fromSlot = 3, toBag = 0, toSlot = 2 } }, moves)
    end)

    it("moves empty slots to the end", function()
        local slots = join(bag(0, { false, { "QUEST", 10 }, false }), bag(1, { { "JUNK", 30 }, false }))
        local moves = Sort.NextMoves(slots)
        assert.same({ { kind = "place", fromBag = 0, fromSlot = 2, toBag = 0, toSlot = 1 } }, moves)
        sortAll(Sort, slots)
        assert.same({ "0:1=10x1", "0:2=30x1", "0:3=0", "1:1=0", "1:2=0" }, arrangement(slots))
    end)

    it("sorts completely full bags by exchanges", function()
        local slots = join(
            bag(0, { { "JUNK", 30 }, { "MISC", 40 }, { "QUEST", 10 } }),
            bag(1, { { "EQUIPMENT", 20 }, { "MISC", 6948 } }))
        local n = sortAll(Sort, slots)
        assert.is_true(n > 0)
        assert.same({ "0:1=6948x1", "0:2=10x1", "0:3=20x1", "1:1=40x1", "1:2=30x1" }, arrangement(slots))
    end)

    it("never exchanges two identical stacks", function()
        local slots = bag(0, { { "MISC", 40 }, { "MISC", 40 }, { "MISC", 40 }, false })
        assert.same({}, (Sort.NextMoves(slots)))
        slots = bag(0, { { "JUNK", 30 }, { "MISC", 40 }, { "MISC", 40 } })
        local n = sortAll(Sort, slots, 1, nil, function(move, current)
            local from = find(current, move.fromBag, move.fromSlot)
            local to = find(current, move.toBag, move.toSlot)
            assert.is_false(to.facts ~= nil and from.facts.itemID == to.facts.itemID
                and from.facts.count == to.facts.count)
        end)
        assert.equal(2, n)
    end)

    it("never puts a keyring slot in a move", function()
        local keys = bag(-1, { false, { "JUNK", 30 }, { "QUEST", 10 } }, { keyring = true, specialty = true })
        local slots = join(bag(0, { { "JUNK", 31 }, { "QUEST", 11 } }), keys)
        sortAll(Sort, slots, 1, nil, function(move)
            assert.are_not.equal(-1, move.fromBag)
            assert.are_not.equal(-1, move.toBag)
        end)
        assert.same({ "0:1=11x1", "0:2=31x1", "-1:1=0", "-1:2=30x1", "-1:3=10x1" }, arrangement(slots))
    end)

    it("treats a specialty bag as its own region", function()
        local quiver = { specialty = true, family = 1 }
        local slots = join(
            bag(0, { { "JUNK", 30 }, { "QUEST", 10 } }),
            bag(1, { false, { "JUNK", 32 }, { "QUEST", 12 } }, quiver),
            bag(2, { false, { "QUEST", 13 } }))
        sortAll(Sort, slots, 1, nil, function(move)
            -- No move leaves the specialty bag or enters it from another region.
            assert.equal(move.fromBag == 1, move.toBag == 1)
        end)
        assert.same({ "0:1=10x1", "0:2=13x1", "1:1=12x1", "1:2=32x1", "1:3=0", "2:1=30x1", "2:2=0" },
            arrangement(slots))
    end)

    it("plans the general region before a specialty bag", function()
        local slots = join(
            bag(1, { { "JUNK", 32 }, { "QUEST", 12 } }, { specialty = true, family = 1 }),
            bag(2, { { "JUNK", 30 }, { "QUEST", 10 } }))
        assert.equal(2, Sort.NextMoves(slots)[1].toBag)
    end)

    describe("NOT_READY", function()
        for _, field in ipairs({ "quality", "classID", "subclassID", "maxStack" }) do
            it("when an occupied slot has no " .. field, function()
                local slots = bag(0, { { "JUNK", 30 }, { "QUEST", 10 } })
                slots[2].facts[field] = nil
                local moves, reason = Sort.NextMoves(slots)
                assert.same({}, moves)
                assert.equal("NOT_READY", reason)
            end)
        end

        it("also for a quest item with no class ID, and when nothing else is out of place", function()
            local slots = bag(0, { { "QUEST", 10 }, { "JUNK", 30 } })
            slots[1].facts.classID = nil
            slots[1].facts.isQuestItem = true
            local moves, reason = Sort.NextMoves(slots)
            assert.same({}, moves)
            assert.equal("NOT_READY", reason)
        end)

        it("not for a keyring slot or an empty slot", function()
            local keys = bag(-1, { { "MISC", 9 } }, { keyring = true, specialty = true })
            keys[1].facts.maxStack = nil
            local moves, reason = Sort.NextMoves(join(bag(0, { { "QUEST", 10 }, false }), keys))
            assert.same({}, moves)
            assert.is_nil(reason)
        end)
    end)

    describe("LOCKED", function()
        it("when the move needs a locked source slot", function()
            local slots = bag(0, { { "JUNK", 30 }, { "QUEST", 10, { locked = true } } })
            local moves, reason = Sort.NextMoves(slots)
            assert.same({}, moves)
            assert.equal("LOCKED", reason)
        end)

        it("when the move needs a locked destination slot", function()
            local slots = bag(0, { { "JUNK", 30, { locked = true } }, { "QUEST", 10 } })
            local moves, reason = Sort.NextMoves(slots)
            assert.same({}, moves)
            assert.equal("LOCKED", reason)
        end)

        it("not when the locked slot is already in place", function()
            local slots = bag(0, { { "QUEST", 10, { locked = true } }, { "JUNK", 30 }, { "MISC", 40 } })
            local moves, reason = Sort.NextMoves(slots)
            assert.is_nil(reason)
            assert.equal(1, #moves)
        end)
    end)

    describe("batches", function()
        local function messy()
            return join(
                bag(0, { { "JUNK", 30 }, { "MISC", 40 }, { "QUEST", 10 }, { "EQUIPMENT", 20 } }),
                bag(1, { { "JUNK", 31 }, { "CRAFTING", 50 }, { "QUEST", 11 }, { "CONSUMABLE", 60 } }))
        end

        it("maxMoves defaults to 1", function()
            assert.equal(1, #Sort.NextMoves(messy()))
            assert.equal(1, #Sort.NextMoves(messy(), nil))
            assert.equal(1, #Sort.NextMoves(messy(), 0))
            assert.equal(1, #Sort.NextMoves(messy(), "4"))
        end)

        it("never exceeds maxMoves and never uses a slot twice", function()
            for _, max in ipairs({ 1, 2, 4, 8 }) do
                local moves = Sort.NextMoves(messy(), max)
                assert.is_true(#moves >= 1 and #moves <= max)
                local seen = {}
                for _, m in ipairs(moves) do
                    for _, key in ipairs({ m.fromBag .. ":" .. m.fromSlot, m.toBag .. ":" .. m.toSlot }) do
                        assert.is_nil(seen[key], "slot used twice in one batch")
                        seen[key] = true
                    end
                end
            end
            assert.is_true(#Sort.NextMoves(messy(), 4) > 1)
        end)

        it("a later move of a batch that needs a locked slot is left for the next call", function()
            local slots = messy()
            slots[8].facts.locked = true
            local moves, reason = Sort.NextMoves(slots, 8)
            assert.is_nil(reason)
            assert.is_true(#moves >= 1)
            for _, m in ipairs(moves) do
                assert.is_false(m.fromBag == 1 and m.fromSlot == 4)
                assert.is_false(m.toBag == 1 and m.toSlot == 4)
            end
        end)
    end)

    it("never returns a move with from == to", function()
        local slots = join(bag(0, { { "JUNK", 30 }, false, { "QUEST", 10 }, { "MISC", 40 } }),
            bag(1, { { "QUEST", 10 }, false }))
        sortAll(Sort, slots, 4, nil, function(move)
            assert.is_false(move.fromBag == move.toBag and move.fromSlot == move.toSlot)
        end)
    end)

    it("does not error on empty or malformed input", function()
        assert.has_no.errors(function()
            assert.same({}, (Sort.NextMoves({})))
            assert.same({}, (Sort.NextMoves(nil)))
            assert.same({}, (Sort.NextMoves("slots")))
            assert.same({}, (Sort.NextMoves({ false, 7, "x" })))
            assert.same({}, (Sort.NextMoves({ {}, { bag = 0 }, { slot = 1 } })))
            local moves, reason = Sort.NextMoves({ { bag = 0, slot = 1, facts = {} } })
            assert.same({}, moves)
            assert.equal("NOT_READY", reason)
            Sort.NextMoves({ { bag = 0, slot = 1, facts = "x" }, { bag = 0, slot = 2, specialty = true } })
        end)
    end)

    it("does not change the slots it is given", function()
        local slots = bag(0, { { "JUNK", 30 }, { "QUEST", 10 }, false })
        local before = arrangement(slots)
        Sort.NextMoves(slots, 4)
        assert.same(before, arrangement(slots))
        assert.equal("JUNK", slots[1].category)
    end)

    it("gives the same result whatever was asked before", function()
        local slots = bag(0, { { "JUNK", 30 }, { "QUEST", 10 }, { "MISC", 40 } })
        local first = Sort.NextMoves(slots)
        Sort.NextMoves(bag(0, { { "MISC", 41 }, { "QUEST", 11 } }), 4)
        Sort.NextMoves({})
        assert.same(first, (Sort.NextMoves(slots)))
    end)

    describe("repeated on a simulated bag", function()
        local CATS = { "QUEST", "EQUIPMENT", "CONSUMABLE", "CRAFTING", "MISC", "JUNK" }

        -- A fixed pseudo-random inventory: 4 general bags and a specialty bag, with gaps.
        local function inventory(seed)
            local state = seed
            local function rnd(n)
                state = (state * 1103515245 + 12345) % 2147483648
                return state % n + 1
            end
            local lists = {}
            for b = 0, 4 do
                local list = {}
                for i = 1, 12 do
                    local r = rnd(10)
                    if r <= 2 then
                        list[i] = false
                    elseif r == 3 and b == 0 then
                        list[i] = { "MISC", 6948 }
                    else
                        local c = rnd(#CATS)
                        list[i] = { CATS[c], c * 100 + rnd(4) }
                    end
                end
                lists[b] = list
            end
            return join(bag(0, lists[0]), bag(1, lists[1]),
                bag(2, lists[2], { specialty = true, family = 8 }), bag(3, lists[3]), bag(4, lists[4]))
        end

        for _, batch in ipairs({ 1, 4 }) do
            it("always ends, keeps every item total and ends in the target order (batch " .. batch .. ")", function()
                for seed = 1, 12 do
                    local slots = inventory(seed)
                    local before = totals(Sort, slots)
                    local n = sortAll(Sort, slots, batch)
                    -- One move at a time fixes at least one slot for good (research R3). In a
                    -- larger batch only the first move is sure to, so the bound is looser.
                    assert.is_true(n <= (batch == 1 and #slots or 2 * #slots), "too many moves")
                    assert.same(before, totals(Sort, slots))
                    assertInOrder(Sort, slots)
                    -- A second pass has nothing to do (SC-004).
                    assert.same({}, (Sort.NextMoves(slots, batch)))
                end
            end)
        end
    end)
end)

-- Run helpers -----------------------------------------------------------------------------------

local function goodEnv(o)
    local env = { canMove = true, inCombat = false, cursorBusy = false, windowShown = true }
    for k, v in pairs(o or {}) do
        env[k] = v
    end
    return env
end

-- Applies the moves of a "move" action the way the game does; the slots that still hold an
-- item afterwards stay locked until unlock() is called for them.
local function perform(slots, action)
    assert.equal("move", action.type)
    for _, move in ipairs(action.moves) do
        apply(slots, move)
        for _, s in ipairs({ find(slots, move.fromBag, move.fromSlot), find(slots, move.toBag, move.toSlot) }) do
            if s.facts then
                s.facts.locked = true
            end
        end
    end
end

local function unlock(slots, bagID, index)
    local s = find(slots, bagID, index)
    if s.facts then
        s.facts.locked = false
    end
end

local function unlockAll(slots)
    for _, s in ipairs(slots) do
        if s.facts then
            s.facts.locked = false
        end
    end
end

-- Drives a run the way ns.Sorter and the game do, with no further input: perform the moves,
-- unlock, report the flush. Returns the last action and the number of "move" actions.
local function drive(run, slots, env, action)
    local n = 0
    for _ = 1, 10 * #slots + 10 do
        if action.type ~= "move" then
            return action, n
        end
        n = n + 1
        perform(slots, action)
        unlockAll(slots)
        action = run:OnSettled(slots, env)
    end
    error("the run did not end")
end

describe("Sort.NewRun (normal path)", function()
    local Sort, run, slots

    before_each(function()
        Sort = newNS().Sort
        run = Sort.NewRun()
        slots = join(
            bag(0, { { "JUNK", 30 }, { "MISC", 40 }, { "QUEST", 10 }, false }),
            bag(1, { { "EQUIPMENT", 20 }, { "QUEST", 11 } }),
            bag(-1, { { "MISC", 9 } }, { keyring = true, specialty = true }))
    end)

    it("starts idle", function()
        assert.equal("IDLE", run.state)
        assert.is_false(run:IsActive())
        assert.is_number(run.token)
    end)

    describe("Start checks, in order", function()
        local cases = {
            { "UNAVAILABLE", { canMove = false, inCombat = true, cursorBusy = true, windowShown = false } },
            { "COMBAT", { inCombat = true, cursorBusy = true, windowShown = false } },
            { "CURSOR", { cursorBusy = true, windowShown = false } },
            { "WINDOW", { windowShown = false } },
        }
        for _, case in ipairs(cases) do
            it(case[1], function()
                local action = run:Start(slots, goodEnv(case[2]))
                assert.same({ type = "stop", reason = case[1] }, action)
                assert.equal("IDLE", run.state)
                assert.is_false(run:IsActive())
            end)
        end

        it("a missing env counts as unavailable", function()
            assert.same({ type = "stop", reason = "UNAVAILABLE" }, run:Start(slots, nil))
        end)
    end)

    it("Start with something to move returns the move and is WAITING with everything recorded", function()
        local action = run:Start(slots, goodEnv())
        assert.equal("move", action.type)
        assert.equal(1, #action.moves)
        assert.equal("WAITING", run.state)
        assert.is_true(run:IsActive())
        -- The batch and every sortable slot's content are recorded before Start returns.
        assert.equal(action.moves, run.moves)
        assert.is_false(run.settled)
        assert.same({ 30, 40, 10, 0, 20, 11 }, run.beforeID)
        assert.same({ 1, 1, 1, 0, 1, 1 }, run.beforeCount)
        assert.equal(1, run.steps)
        assert.equal(18, run.limit)
    end)

    it("lock events raised by the caller's own pickups are recognised at once", function()
        local action = run:Start(slots, goodEnv())
        local move = action.moves[1]
        find(slots, move.fromBag, move.fromSlot).facts.locked = true
        assert.same({ type = "wait" }, run:OnLock(slots, goodEnv(), move.fromBag, move.fromSlot, true))
        find(slots, move.toBag, move.toSlot).facts.locked = true
        assert.same({ type = "wait" }, run:OnLock(slots, goodEnv(), move.toBag, move.toSlot, true))
        assert.is_true(run:IsActive())
    end)

    it("Start with nothing to move returns done and stays IDLE", function()
        local sorted = bag(0, { { "QUEST", 10 }, { "JUNK", 30 }, false })
        assert.same({ type = "done" }, run:Start(sorted, goodEnv()))
        assert.equal("IDLE", run.state)
        assert.is_false(run:IsActive())
    end)

    describe("goes on only after both the flush and the unlock", function()
        local move

        before_each(function()
            local action = run:Start(slots, goodEnv())
            move = action.moves[1]
            perform(slots, action)
        end)

        it("flush first, then the unlocks", function()
            assert.same({ type = "wait" }, run:OnSettled(slots, goodEnv()))
            unlock(slots, move.fromBag, move.fromSlot)
            assert.same({ type = "wait" }, run:OnLock(slots, goodEnv(), move.fromBag, move.fromSlot, false))
            unlock(slots, move.toBag, move.toSlot)
            local nextAction = run:OnLock(slots, goodEnv(), move.toBag, move.toSlot, false)
            assert.equal("move", nextAction.type)
            assert.is_true(run:IsActive())
        end)

        it("unlocks first, then the flush", function()
            unlock(slots, move.fromBag, move.fromSlot)
            assert.same({ type = "wait" }, run:OnLock(slots, goodEnv(), move.fromBag, move.fromSlot, false))
            unlock(slots, move.toBag, move.toSlot)
            assert.same({ type = "wait" }, run:OnLock(slots, goodEnv(), move.toBag, move.toSlot, false))
            local nextAction = run:OnSettled(slots, goodEnv())
            assert.equal("move", nextAction.type)
        end)

        it("a second flush while a slot is still locked keeps waiting", function()
            assert.same({ type = "wait" }, run:OnSettled(slots, goodEnv()))
            assert.same({ type = "wait" }, run:OnSettled(slots, goodEnv()))
            assert.is_true(run:IsActive())
        end)
    end)

    it("issues moves until done without further input (SC-001)", function()
        local before = totals(Sort, slots)
        local last, n = drive(run, slots, goodEnv(), run:Start(slots, goodEnv()))
        assert.same({ type = "done" }, last)
        assert.is_true(n >= 2)
        assert.equal("IDLE", run.state)
        assert.same(before, totals(Sort, slots))
        assert.same({ "0:1=10x1", "0:2=11x1", "0:3=20x1", "0:4=40x1", "1:1=30x1", "1:2=0", "-1:1=9x1" },
            arrangement(slots))
        -- The next click has nothing to do.
        assert.same({ type = "done" }, run:Start(slots, goodEnv()))
    end)

    it("Start while WAITING cancels and starts nothing (FR-013)", function()
        run:Start(slots, goodEnv())
        local before = arrangement(slots)
        assert.same({ type = "stop", reason = "CANCELLED" }, run:Start(slots, goodEnv()))
        assert.equal("IDLE", run.state)
        assert.is_false(run:IsActive())
        assert.same({}, run.moves)
        assert.same(before, arrangement(slots))
        -- A cancelled run never goes on.
        assert.same({ type = "wait" }, run:OnSettled(slots, goodEnv()))
        assert.is_false(run:IsActive())
    end)

    it("the next Start after a cancel begins a new run", function()
        run:Start(slots, goodEnv())
        run:Start(slots, goodEnv())
        local action = run:Start(slots, goodEnv())
        assert.equal("move", action.type)
        assert.is_true(run:IsActive())
        assert.equal(1, run.steps)
    end)

    it("Stop ends a waiting run with the given reason", function()
        run:Start(slots, goodEnv())
        assert.same({ type = "stop", reason = "WINDOW" }, run:Stop("WINDOW"))
        assert.equal("IDLE", run.state)
    end)

    it("Stop, OnSettled and OnLock from IDLE return wait", function()
        assert.same({ type = "wait" }, run:Stop("WINDOW"))
        assert.same({ type = "wait" }, run:OnSettled(slots, goodEnv()))
        assert.same({ type = "wait" }, run:OnLock(slots, goodEnv(), 0, 1, true))
        assert.same({ type = "wait" }, run:OnLock(slots, goodEnv(), 16, nil, true))
        assert.equal("IDLE", run.state)
    end)

    it("token changes on every start, issued move and stop", function()
        local seen = { [run.token] = true }
        local function changed()
            assert.is_nil(seen[run.token], "token did not change")
            seen[run.token] = true
        end
        run:Start(slots, goodEnv())                     -- start + move
        changed()
        run:Stop("WINDOW")                              -- stop
        changed()
        run:Start(slots, goodEnv({ inCombat = true }))  -- a start that is refused
        changed()
        local action = run:Start(slots, goodEnv())
        changed()
        perform(slots, action)
        unlockAll(slots)
        action = run:OnSettled(slots, goodEnv())        -- next move
        assert.equal("move", action.type)
        changed()
        run:Start(slots, goodEnv())                     -- cancel
        changed()
        -- Waiting does not change it.
        action = run:Start(slots, goodEnv())
        local token = run.token
        perform(slots, action)
        assert.same({ type = "wait" }, run:OnSettled(slots, goodEnv()))
        assert.equal(token, run.token)
    end)

    it("two runs do not share state", function()
        local other = Sort.NewRun()
        run:Start(slots, goodEnv())
        assert.is_false(other:IsActive())
        assert.same({}, other.moves)
    end)
end)

describe("Sort.NewRun (stop rules)", function()
    local Sort, run, slots, action, move

    -- Every stop leaves the run IDLE for good (FR-004).
    local function assertStopped(result, reason)
        assert.same({ type = "stop", reason = reason }, result)
        assert.equal("IDLE", run.state)
        assert.is_false(run:IsActive())
        assert.same({ type = "wait" }, run:OnSettled(slots, goodEnv()))
        assert.same({ type = "wait" }, run:OnLock(slots, goodEnv(), 0, 1, false))
        assert.same({ type = "wait" }, run:OnLock(slots, goodEnv(), 0, 1, true))
        assert.is_false(run:IsActive())
    end

    before_each(function()
        Sort = newNS().Sort
        run = Sort.NewRun()
        slots = join(
            bag(0, { { "JUNK", 30 }, { "MISC", 40 }, { "QUEST", 10 }, false }),
            bag(1, { { "EQUIPMENT", 20 }, { "QUEST", 11 }, { "CONSUMABLE", 60, { count = 3, maxStack = 20 } } }),
            bag(-1, { { "MISC", 9 } }, { keyring = true, specialty = true }))
        action = run:Start(slots, goodEnv())
        move = action.moves[1]
    end)

    describe("repeats the Start checks on every event", function()
        local cases = {
            { "UNAVAILABLE", { canMove = false, inCombat = true } },
            { "COMBAT", { inCombat = true, cursorBusy = true } },
            { "CURSOR", { cursorBusy = true, windowShown = false } },
            { "WINDOW", { windowShown = false } },
        }
        for _, case in ipairs(cases) do
            it(case[1] .. " at OnSettled", function()
                perform(slots, action)
                unlockAll(slots)
                assertStopped(run:OnSettled(slots, goodEnv(case[2])), case[1])
            end)

            it(case[1] .. " at OnLock, also while the batch is still out", function()
                perform(slots, action)
                assertStopped(run:OnLock(slots, goodEnv(case[2]), move.fromBag, move.fromSlot, true), case[1])
            end)
        end
    end)

    it("a flush while the batch's slots are still locked waits and is not STUCK", function()
        -- Something else updated the bags before the server answered the move.
        find(slots, move.fromBag, move.fromSlot).facts.locked = true
        find(slots, move.toBag, move.toSlot).facts.locked = true
        assert.same({ type = "wait" }, run:OnSettled(slots, goodEnv()))
        assert.is_true(run:IsActive())
        -- The answer arrives: the slots change and unlock.
        unlockAll(slots)
        apply(slots, move)
        assert.equal("move", run:OnLock(slots, goodEnv(), move.toBag, move.toSlot, false).type)
    end)

    describe("CHANGED", function()
        it("when loot arrived in an empty slot outside the batch", function()
            perform(slots, action)
            unlockAll(slots)
            local free = find(slots, 0, 4)
            free.facts, free.category = facts(77), "MISC"
            assertStopped(run:OnSettled(slots, goodEnv()), "CHANGED")
        end)

        it("when an item outside the batch was used up", function()
            perform(slots, action)
            unlockAll(slots)
            find(slots, 1, 3).facts.count = 2
            assertStopped(run:OnSettled(slots, goodEnv()), "CHANGED")
        end)

        it("when a slot outside the batch was emptied", function()
            perform(slots, action)
            unlockAll(slots)
            local used = find(slots, 1, 3)
            used.facts, used.category = nil, nil
            -- The flush came first; the unlock completes the pair.
            find(slots, move.toBag, move.toSlot).facts.locked = true
            assert.same({ type = "wait" }, run:OnSettled(slots, goodEnv()))
            unlockAll(slots)
            assertStopped(run:OnLock(slots, goodEnv(), move.toBag, move.toSlot, false), "CHANGED")
        end)

        it("when the number of sortable slots changed (a bag was swapped)", function()
            perform(slots, action)
            unlockAll(slots)
            slots[#slots + 1] = slot(2, 1)
            assertStopped(run:OnSettled(slots, goodEnv()), "CHANGED")
        end)

        it("is checked before STUCK, but only once the batch has settled", function()
            find(slots, 1, 3).facts.count = 2
            find(slots, move.fromBag, move.fromSlot).facts.locked = true
            assert.same({ type = "wait" }, run:OnSettled(slots, goodEnv()))
            unlockAll(slots)
            assertStopped(run:OnSettled(slots, goodEnv()), "CHANGED")
        end)

        it("not for a keyring slot", function()
            perform(slots, action)
            unlockAll(slots)
            local key = find(slots, -1, 1)
            key.facts, key.category = nil, nil
            assert.equal("move", run:OnSettled(slots, goodEnv()).type)
        end)
    end)

    describe("STUCK", function()
        it("when the batch settled, is unlocked and its slots are unchanged", function()
            assertStopped(run:OnSettled(slots, goodEnv()), "STUCK")
        end)

        it("not before the flush", function()
            assert.same({ type = "wait" }, run:OnLock(slots, goodEnv(), move.fromBag, move.fromSlot, false))
            assert.is_true(run:IsActive())
        end)

        it("when the steps reach the limit of 3 x the sortable slots", function()
            assert.equal(3 * 7, run.limit)
            run.limit = 2
            perform(slots, action)
            unlockAll(slots)
            action = run:OnSettled(slots, goodEnv())
            assert.equal("move", action.type)
            assert.equal(2, run.steps)
            perform(slots, action)
            unlockAll(slots)
            assertStopped(run:OnSettled(slots, goodEnv()), "STUCK")
        end)

        it("the limit is taken at the start and does not stop an ordinary run", function()
            local last = drive(run, slots, goodEnv(), action)
            assert.same({ type = "done" }, last)
            assert.is_true(run.steps < run.limit)
        end)

        it("OnRefused for a place move", function()
            assert.equal("place", move.kind)
            assertStopped(run:OnRefused(slots, goodEnv(), move), "STUCK")
        end)

        it("OnRefused from IDLE returns wait", function()
            run:Stop("WINDOW")
            assert.same({ type = "wait" }, run:OnRefused(slots, goodEnv(), move))
        end)
    end)

    describe("PLAYER", function()
        it("when a slot outside the batch gets locked", function()
            find(slots, 1, 3).facts.locked = true
            assertStopped(run:OnLock(slots, goodEnv(), 1, 3, true), "PLAYER")
        end)

        it("when a keyring slot gets locked", function()
            assertStopped(run:OnLock(slots, goodEnv(), -1, 1, true), "PLAYER")
        end)

        it("when the event has no slot (equipped gear), locked or not", function()
            assertStopped(run:OnLock(slots, goodEnv(), 16, nil, true), "PLAYER")
            action = run:Start(slots, goodEnv())
            assert.equal("move", action.type)
            assertStopped(run:OnLock(slots, goodEnv(), 16, nil, false), "PLAYER")
        end)

        it("is decided before the Start checks", function()
            assertStopped(run:OnLock(slots, goodEnv({ inCombat = true }), 1, 3, true), "PLAYER")
        end)

        it("not for a lock event on the batch's own slots", function()
            find(slots, move.fromBag, move.fromSlot).facts.locked = true
            assert.same({ type = "wait" }, run:OnLock(slots, goodEnv(), move.fromBag, move.fromSlot, true))
            find(slots, move.toBag, move.toSlot).facts.locked = true
            assert.same({ type = "wait" }, run:OnLock(slots, goodEnv(), move.toBag, move.toSlot, true))
            assert.is_true(run:IsActive())
        end)

        it("not for an unlock outside the batch", function()
            assert.same({ type = "wait" }, run:OnLock(slots, goodEnv(), 1, 3, false))
            assert.is_true(run:IsActive())
        end)
    end)

    describe("a LOCKED plan", function()
        before_each(function()
            run:Stop("CANCELLED")
            -- The first move needs slot 0:1, which is locked.
            find(slots, 0, 1).facts.locked = true
            action = run:Start(slots, goodEnv())
        end)

        it("waits with an empty batch", function()
            assert.equal("wait", action.type)
            assert.is_true(action.locked)
            assert.is_true(run:IsActive())
            assert.same({}, run.moves)
            assert.equal(0, run.steps)
        end)

        it("changes the token once, when the wait begins", function()
            local token = run.token
            local again = run:OnSettled(slots, goodEnv())
            assert.same({ type = "wait" }, again)
            assert.equal(token, run.token)
        end)

        it("is planned again at the unlock", function()
            unlock(slots, 0, 1)
            local nextAction = run:OnLock(slots, goodEnv(), 0, 1, false)
            assert.equal("move", nextAction.type)
            assert.equal(1, run.steps)
            assert.same({ type = "done" }, (drive(run, slots, goodEnv(), nextAction)))
        end)

        it("is planned again at a flush", function()
            unlock(slots, 0, 1)
            assert.equal("move", run:OnSettled(slots, goodEnv()).type)
        end)

        it("a new lock during the wait is the player", function()
            find(slots, 1, 3).facts.locked = true
            assertStopped(run:OnLock(slots, goodEnv(), 1, 3, true), "PLAYER")
        end)

        it("a change during the wait gives CHANGED", function()
            find(slots, 1, 3).facts.count = 1
            assertStopped(run:OnSettled(slots, goodEnv()), "CHANGED")
        end)

        it("after a move, waits and is not STUCK", function()
            run:Stop("CANCELLED")
            unlockAll(slots)
            action = run:Start(slots, goodEnv())
            perform(slots, action)
            unlockAll(slots)
            -- The next move needs a slot the game still holds locked.
            local probe = Sort.NextMoves(slots)[1]
            find(slots, probe.fromBag, probe.fromSlot).facts.locked = true
            local token = run.token
            local waiting = run:OnSettled(slots, goodEnv())
            assert.equal("wait", waiting.type)
            assert.is_true(waiting.locked)
            assert.are_not.equal(token, run.token)
            assert.is_true(run:IsActive())
            unlockAll(slots)
            assert.equal("move", run:OnLock(slots, goodEnv(), probe.fromBag, probe.fromSlot, false).type)
        end)
    end)

    describe("NOT_READY", function()
        it("stops at Start", function()
            run:Stop("CANCELLED")
            find(slots, 1, 1).facts.maxStack = nil
            assertStopped(run:Start(slots, goodEnv()), "NOT_READY")
        end)

        it("stops when found later", function()
            perform(slots, action)
            unlockAll(slots)
            find(slots, 1, 2).facts.quality = nil
            assertStopped(run:OnSettled(slots, goodEnv()), "NOT_READY")
        end)
    end)

    it("every stop reason is one of the data model's", function()
        local known = {}
        for _, reason in ipairs({ "COMBAT", "COMBAT_STARTED", "CURSOR", "PLAYER", "CHANGED", "WINDOW",
            "INTERACTION", "NOT_READY", "TIMEOUT", "STUCK", "UNAVAILABLE", "CANCELLED" }) do
            known[reason] = true
        end
        local function check(result)
            assert.equal("stop", result.type)
            assert.is_true(known[result.reason] == true, tostring(result.reason))
        end
        check(run:OnSettled(slots, goodEnv()))                              -- STUCK
        check(run:Start(slots, goodEnv({ canMove = false })))               -- UNAVAILABLE
        check(run:Start(slots, goodEnv({ inCombat = true })))               -- COMBAT
        check(run:Start(slots, goodEnv({ cursorBusy = true })))             -- CURSOR
        check(run:Start(slots, goodEnv({ windowShown = false })))           -- WINDOW
        run:Start(slots, goodEnv())
        check(run:Start(slots, goodEnv()))                                  -- CANCELLED
        run:Start(slots, goodEnv())
        check(run:OnLock(slots, goodEnv(), 16, nil, true))                  -- PLAYER
        run:Start(slots, goodEnv())
        find(slots, 1, 3).facts.count = 1
        find(slots, move.fromBag, move.fromSlot).facts.itemID = 99
        check(run:OnSettled(slots, goodEnv()))                              -- CHANGED
        find(slots, 1, 1).facts.classID = nil
        check(run:Start(slots, goodEnv()))                                  -- NOT_READY
    end)
end)

describe("Sort.NextMoves (merge)", function()
    local Sort

    -- A stack of item `id` with `count` of at most 20.
    local function stack(category, id, count, max)
        return { category, id, { count = count, maxStack = max or 20 } }
    end

    -- Partial stacks per region and item: partials["general"][itemID] = number of them.
    local function partials(slots)
        local out = {}
        for _, s in ipairs(slots) do
            if Sort.Sortable(s) and s.facts and s.facts.count < s.facts.maxStack then
                local region = s.specialty and ("bag" .. s.bag) or "general"
                out[region] = out[region] or {}
                out[region][s.facts.itemID] = (out[region][s.facts.itemID] or 0) + 1
            end
        end
        return out
    end

    before_each(function()
        Sort = newNS().Sort
    end)

    it("plans merges before places", function()
        -- Slot 1 is out of place, but the two partial stacks come first.
        local slots = bag(0, { { "JUNK", 30 }, stack("CONSUMABLE", 60, 5), { "QUEST", 10 },
            stack("CONSUMABLE", 60, 8) })
        local moves, reason = Sort.NextMoves(slots)
        assert.is_nil(reason)
        assert.same({ { kind = "merge", fromBag = 0, fromSlot = 2, toBag = 0, toSlot = 4 } }, moves)
        -- Places follow once nothing is left to merge.
        apply(slots, moves[1])
        assert.equal("place", Sort.NextMoves(slots)[1].kind)
    end)

    it("moves the smaller stack onto the larger one", function()
        local slots = bag(0, { stack("MISC", 40, 12), stack("MISC", 40, 3) })
        assert.same({ { kind = "merge", fromBag = 0, fromSlot = 2, toBag = 0, toSlot = 1 } },
            (Sort.NextMoves(slots)))
        slots = bag(0, { stack("MISC", 40, 3), stack("MISC", 40, 12) })
        assert.same({ { kind = "merge", fromBag = 0, fromSlot = 1, toBag = 0, toSlot = 2 } },
            (Sort.NextMoves(slots)))
    end)

    it("with equal counts takes the later one in bag order as from", function()
        local slots = join(bag(0, { stack("MISC", 40, 7), false }), bag(1, { stack("MISC", 40, 7) }))
        assert.same({ { kind = "merge", fromBag = 1, fromSlot = 1, toBag = 0, toSlot = 1 } },
            (Sort.NextMoves(slots)))
    end)

    it("with several partial stacks takes the smallest onto the largest", function()
        local slots = bag(0, { stack("MISC", 40, 5), stack("MISC", 40, 12), stack("MISC", 40, 8),
            stack("MISC", 40, 5) })
        assert.same({ { kind = "merge", fromBag = 0, fromSlot = 4, toBag = 0, toSlot = 2 } },
            (Sort.NextMoves(slots)))
    end)

    it("needs two partial stacks of one item", function()
        -- One partial and one full stack; partial stacks of two different items.
        local slots = bag(0, { stack("MISC", 40, 20), stack("MISC", 40, 3), stack("MISC", 41, 3) })
        assert.same({}, (Sort.NextMoves(slots)))
    end)

    it("never merges full stacks or items that do not stack", function()
        local slots = bag(0, { stack("MISC", 40, 20), stack("MISC", 40, 20), { "MISC", 41 }, { "MISC", 41 },
            stack("MISC", 42, 1, 1), stack("MISC", 42, 1, 1) })
        assert.same({}, (Sort.NextMoves(slots)))
    end)

    it("does not merge across a general-purpose and a specialty bag that does not accept the item", function()
        local slots = join(bag(0, { stack("MISC", 40, 5) }),
            bag(1, { stack("MISC", 40, 6) }, { specialty = true, family = 8 }))
        assert.same({}, (Sort.NextMoves(slots)))
    end)

    it("merges inside a specialty bag", function()
        local slots = join(bag(0, { { "QUEST", 10 } }),
            bag(1, { stack("MISC", 40, 5), false, stack("MISC", 40, 6) }, { specialty = true, family = 8 }))
        assert.same({ { kind = "merge", fromBag = 1, fromSlot = 1, toBag = 1, toSlot = 3 } },
            (Sort.NextMoves(slots)))
    end)

    it("gives LOCKED when a stack of the merge is locked", function()
        local slots = bag(0, { stack("MISC", 40, 5), stack("MISC", 40, 6) })
        slots[1].facts.locked = true
        local moves, reason = Sort.NextMoves(slots)
        assert.same({}, moves)
        assert.equal("LOCKED", reason)
    end)

    it("puts merges of different items in one batch, never a slot twice", function()
        local slots = bag(0, { stack("MISC", 40, 5), stack("MISC", 41, 5), stack("MISC", 40, 6),
            stack("MISC", 41, 6), stack("MISC", 40, 2) })
        local moves = Sort.NextMoves(slots, 4)
        assert.same({
            { kind = "merge", fromBag = 0, fromSlot = 5, toBag = 0, toSlot = 3 },
            { kind = "merge", fromBag = 0, fromSlot = 2, toBag = 0, toSlot = 4 },
        }, moves)
    end)

    it("does not place while a merge is still waiting for a slot of the batch", function()
        local slots = bag(0, { { "JUNK", 30 }, { "QUEST", 10 }, stack("MISC", 40, 5), stack("MISC", 40, 6),
            stack("MISC", 40, 2) })
        local moves = Sort.NextMoves(slots, 4)
        assert.equal(1, #moves)
        assert.equal("merge", moves[1].kind)
    end)

    for _, batch in ipairs({ 1, 4 }) do
        it("after repeated application leaves at most one partial stack per item and region (batch "
            .. batch .. ")", function()
            local slots = join(
                bag(0, { stack("CONSUMABLE", 60, 5), { "JUNK", 30 }, stack("CONSUMABLE", 60, 19),
                    stack("CRAFTING", 50, 1), stack("CONSUMABLE", 60, 20) }),
                bag(1, { stack("CRAFTING", 50, 1), stack("CONSUMABLE", 60, 7), false, stack("CRAFTING", 50, 18),
                    stack("CONSUMABLE", 61, 4, 5), stack("CONSUMABLE", 61, 4, 5) }),
                bag(2, { stack("CRAFTING", 50, 3), stack("CRAFTING", 50, 4), stack("CRAFTING", 50, 20) },
                    { specialty = true, family = 8 }))
            local before = totals(Sort, slots)
            sortAll(Sort, slots, batch)
            assert.same(before, totals(Sort, slots))
            for _, perItem in pairs(partials(slots)) do
                for itemID, n in pairs(perItem) do
                    assert.is_true(n <= 1, "item " .. itemID .. " has " .. n .. " partial stacks")
                end
            end
            assertInOrder(Sort, slots)
            assert.same({}, (Sort.NextMoves(slots, batch)))
        end)
    end
end)

describe("Sort specialty bags", function()
    local Sort

    -- Bag families (bit masks): 1 = quiver, 4 = soul bag, 8 = leatherworking, 32 = herb bag.
    local QUIVER = { specialty = true, family = 1 }
    local HERBS = { specialty = true, family = 32 }

    local function arrow(count)
        return { "MISC", 2512, { count = count or 200, maxStack = 200, itemFamily = 1 } }
    end

    local function herb(id, count)
        return { "CRAFTING", id, { count = count or 20, maxStack = 20, itemFamily = 32 } }
    end

    before_each(function()
        Sort = newNS().Sort
    end)

    describe("Accepts", function()
        it("is true only when both families are numbers sharing a bit", function()
            assert.is_true(Sort.Accepts(1, 1))
            assert.is_true(Sort.Accepts(4, 4))
            assert.is_false(Sort.Accepts(1, 2))
            assert.is_false(Sort.Accepts(4, 8))
            assert.is_false(Sort.Accepts(8, 4))
        end)

        it("handles several bits", function()
            assert.is_true(Sort.Accepts(6, 4))    -- 110 and 100
            assert.is_true(Sort.Accepts(4, 6))
            assert.is_true(Sort.Accepts(5, 6))    -- 101 and 110 share 100
            assert.is_false(Sort.Accepts(5, 10))  -- 0101 and 1010
            assert.is_true(Sort.Accepts(1 + 32 + 512, 32))
            assert.is_false(Sort.Accepts(1 + 32 + 512, 2 + 64 + 1024))
        end)

        it("handles high bits", function()
            assert.is_true(Sort.Accepts(2 ^ 20, 2 ^ 20))
            assert.is_true(Sort.Accepts(2 ^ 20 + 1, 2 ^ 20 + 2))
            assert.is_false(Sort.Accepts(2 ^ 20, 2 ^ 21))
            assert.is_true(Sort.Accepts(2 ^ 31, 2 ^ 31 + 2 ^ 3))
            assert.is_false(Sort.Accepts(2 ^ 31, 2 ^ 31 - 1))
        end)

        it("0 and nil accept nothing", function()
            assert.is_false(Sort.Accepts(0, 0))
            assert.is_false(Sort.Accepts(0, 4))
            assert.is_false(Sort.Accepts(4, 0))
            assert.is_false(Sort.Accepts(nil, 4))
            assert.is_false(Sort.Accepts(4, nil))
            assert.is_false(Sort.Accepts(nil, nil))
            assert.is_false(Sort.Accepts("4", 4))
            assert.is_false(Sort.Accepts(4, true))
            assert.is_false(Sort.Accepts(-4, 4))
        end)

        it("needs no bit library", function()
            local savedBit = _G.bit
            _G.bit = nil
            local ok, result = pcall(Sort.Accepts, 12, 8)
            _G.bit = savedBit
            assert.is_true(ok)
            assert.is_true(result)
        end)
    end)

    describe("RefusedKey", function()
        it("is distinct per (item, bag) pair and stable", function()
            assert.equal(Sort.RefusedKey(2512, 1), Sort.RefusedKey(2512, 1))
            local seen = {}
            for _, pair in ipairs({ { 2512, 1 }, { 2512, 2 }, { 2513, 1 }, { 25, 121 }, { 251, 21 }, { 1, 2512 } }) do
                local key = Sort.RefusedKey(pair[1], pair[2])
                assert.is_nil(seen[key])
                seen[key] = true
            end
        end)
    end)

    describe("stow", function()
        it("takes the first accepted general slot into the first empty slot of the first such bag", function()
            local slots = join(
                bag(0, { { "QUEST", 10 }, herb(785), arrow() }),
                bag(1, { arrow(), false, false }, QUIVER),
                bag(2, { false, false }, HERBS),
                bag(3, { false }, { specialty = true, family = 32 }))
            local moves, reason = Sort.NextMoves(slots)
            assert.is_nil(reason)
            assert.same({ { kind = "stow", fromBag = 0, fromSlot = 2, toBag = 2, toSlot = 1 } }, moves)
            apply(slots, moves[1])
            assert.same({ { kind = "stow", fromBag = 0, fromSlot = 3, toBag = 1, toSlot = 2 } },
                (Sort.NextMoves(slots)))
        end)

        it("comes after merges and before places", function()
            local slots = join(
                bag(0, { { "JUNK", 30 }, { "QUEST", 10 }, herb(785), { "CONSUMABLE", 60, { count = 2, maxStack = 5 } },
                    { "CONSUMABLE", 60, { count = 2, maxStack = 5 } } }),
                bag(1, { false, false }, HERBS))
            local kinds = {}
            sortAll(Sort, slots, 1, nil, function(move)
                kinds[#kinds + 1] = move.kind
            end)
            assert.equal("merge", kinds[1])
            assert.equal("stow", kinds[2])
            for i = 3, #kinds do
                assert.equal("place", kinds[i])
            end
            assert.is_true(#kinds >= 3)
        end)

        it("never stows an item whose family is nil or 0", function()
            local slots = join(
                bag(0, { { "CRAFTING", 785, { maxStack = 20, count = 20 } },
                    { "CRAFTING", 786, { maxStack = 20, count = 20, itemFamily = 0 } } }),
                bag(1, { false, false }, HERBS))
            assert.same({}, (Sort.NextMoves(slots)))
        end)

        it("never stows into a bag that does not accept the item", function()
            local slots = join(bag(0, { arrow() }), bag(1, { false }, HERBS))
            assert.same({}, (Sort.NextMoves(slots)))
        end)

        it("uses the next accepting bag when the first is full", function()
            local slots = join(
                bag(0, { herb(785) }),
                bag(1, { herb(786) }, HERBS),
                bag(2, { false, false }, HERBS))
            assert.same({ { kind = "stow", fromBag = 0, fromSlot = 1, toBag = 2, toSlot = 1 } },
                (Sort.NextMoves(slots)))
        end)

        it("with every accepting bag full the item stays in the general region and is placed there", function()
            local slots = join(
                bag(0, { { "JUNK", 30 }, herb(785), { "QUEST", 10 } }),
                bag(1, { herb(786), herb(787) }, HERBS))
            sortAll(Sort, slots, 1, nil, function(move)
                assert.equal("place", move.kind)
                assert.equal(0, move.fromBag)
                assert.equal(0, move.toBag)
            end)
            assert.same({ "0:1=10x1", "0:2=785x20", "0:3=30x1", "1:1=786x20", "1:2=787x20" }, arrangement(slots))
        end)

        it("sorts the specialty bag inside after stowing", function()
            local function herbOf(category, id)
                return { category, id, { count = 20, maxStack = 20, itemFamily = 32 } }
            end
            local slots = join(
                bag(0, { herbOf("JUNK", 790), { "QUEST", 10 }, herbOf("QUEST", 785) }),
                bag(1, { false, herbOf("MISC", 787), false, false }, HERBS))
            sortAll(Sort, slots)
            assert.same({ "0:1=10x1", "0:2=0", "0:3=0", "1:1=785x20", "1:2=787x20", "1:3=790x20", "1:4=0" },
                arrangement(slots))
        end)

        it("stows several items in one batch, each into its own slot", function()
            local slots = join(bag(0, { herb(785), herb(786), herb(787) }), bag(1, { false, false }, HERBS))
            local moves = Sort.NextMoves(slots, 4)
            assert.same({
                { kind = "stow", fromBag = 0, fromSlot = 1, toBag = 1, toSlot = 1 },
                { kind = "stow", fromBag = 0, fromSlot = 2, toBag = 1, toSlot = 2 },
            }, moves)
        end)
    end)

    describe("merge across regions", function()
        it("moves a general partial stack onto a partial stack of the same item in a specialty bag", function()
            local slots = join(bag(0, { { "QUEST", 10 }, herb(785, 4) }), bag(1, { herb(785, 9), false }, HERBS))
            assert.same({ { kind = "merge", fromBag = 0, fromSlot = 2, toBag = 1, toSlot = 1 } },
                (Sort.NextMoves(slots)))
        end)

        it("never the reverse, also when the specialty stack is the smaller one", function()
            local slots = join(bag(0, { herb(785, 15) }), bag(1, { herb(785, 2) }, HERBS))
            assert.same({ { kind = "merge", fromBag = 0, fromSlot = 1, toBag = 1, toSlot = 1 } },
                (Sort.NextMoves(slots)))
        end)

        it("comes after the merges inside a region", function()
            local slots = join(bag(0, { herb(785, 4), herb(785, 3) }), bag(1, { herb(785, 9) }, HERBS))
            assert.same({ { kind = "merge", fromBag = 0, fromSlot = 2, toBag = 0, toSlot = 1 } },
                (Sort.NextMoves(slots)))
        end)

        it("does not merge partial stacks in two different specialty bags with each other (US2-2)", function()
            local slots = join(bag(0, { { "QUEST", 10 } }), bag(1, { herb(785, 4) }, HERBS),
                bag(2, { herb(785, 9) }, HERBS))
            assert.same({}, (Sort.NextMoves(slots)))
        end)

        it("does not merge onto a full stack or into a bag that does not accept the item", function()
            local slots = join(bag(0, { herb(785, 4) }), bag(1, { herb(785, 20) }, HERBS),
                bag(2, { { "CRAFTING", 785, { count = 5, maxStack = 20, itemFamily = 32 } } }, QUIVER))
            assert.same({}, (Sort.NextMoves(slots)))
        end)

        it("leaves at most one partial stack in each region", function()
            local slots = join(
                bag(0, { herb(785, 4), herb(785, 20), herb(785, 19) }),
                bag(1, { herb(785, 9), herb(785, 20) }, HERBS))
            local before = totals(Sort, slots)
            sortAll(Sort, slots)
            assert.same(before, totals(Sort, slots))
            -- 72 herbs. General region: 4 goes onto 19 (20, rest 3); the rest 3 goes onto the
            -- bag's 9. Each region ends with at most one partial stack, and nothing left the bag.
            assert.same({ "0:1=785x20", "0:2=785x20", "0:3=0" }, { unpack(arrangement(slots), 1, 3) })
            local inBag = { slots[4].facts.count, slots[5].facts.count }
            table.sort(inBag)
            assert.same({ 12, 20 }, inBag)
        end)
    end)

    describe("refused pairs", function()
        local slots, refused

        before_each(function()
            slots = join(
                bag(0, { { "JUNK", 30 }, herb(785, 4), { "QUEST", 10 }, herb(786) }),
                bag(1, { herb(785, 9), false }, HERBS))
            refused = { [Sort.RefusedKey(785, 1)] = true, [Sort.RefusedKey(786, 1)] = true }
        end)

        it("are neither stowed nor merged across regions", function()
            sortAll(Sort, slots, 1, refused, function(move)
                assert.equal("place", move.kind)
                assert.equal(0, move.toBag)
            end)
        end)

        it("are placed in the general region with the rest", function()
            sortAll(Sort, slots, 1, refused)
            assert.same({ "0:1=10x1", "0:2=785x4", "0:3=786x20", "0:4=30x1", "1:1=785x9", "1:2=0" },
                arrangement(slots))
        end)

        it("only that item and that bag are left out", function()
            refused = { [Sort.RefusedKey(785, 1)] = true }
            local moves = Sort.NextMoves(slots, 1, refused)
            assert.same({ { kind = "stow", fromBag = 0, fromSlot = 4, toBag = 1, toSlot = 2 } }, moves)
            -- A pair refused for bag 1 may still go into another accepting bag.
            slots = join(slots, bag(2, { false }, HERBS))
            moves = Sort.NextMoves(slots, 1, { [Sort.RefusedKey(785, 1)] = true, [Sort.RefusedKey(786, 1)] = true })
            assert.same({ { kind = "stow", fromBag = 0, fromSlot = 2, toBag = 2, toSlot = 1 } }, moves)
        end)

        it("a refused argument that is not a table is ignored", function()
            assert.equal("merge", Sort.NextMoves(slots, 1, "x")[1].kind)
            assert.equal("merge", Sort.NextMoves(slots, 1, nil)[1].kind)
        end)
    end)

    it("no move leaves a specialty bag or enters a bag that does not accept the item", function()
        local function inventory(seed)
            local state = seed
            local function rnd(n)
                state = (state * 1103515245 + 12345) % 2147483648
                return state % n + 1
            end
            local function list(n)
                local out = {}
                for i = 1, n do
                    local r = rnd(8)
                    if r <= 2 then
                        out[i] = false
                    elseif r <= 4 then
                        out[i] = herb(784 + rnd(3), rnd(20))
                    elseif r == 5 then
                        out[i] = arrow(rnd(200))
                    else
                        out[i] = { ({ "QUEST", "JUNK", "MISC" })[rnd(3)], 100 + rnd(6) }
                    end
                end
                return out
            end
            return join(bag(0, list(10)), bag(1, list(6), HERBS), bag(2, list(8)), bag(3, list(4), QUIVER))
        end
        for _, batch in ipairs({ 1, 4 }) do
            for seed = 1, 10 do
                local slots = inventory(seed)
                local before = totals(Sort, slots)
                sortAll(Sort, slots, batch, nil, function(move, current)
                    local from = find(current, move.fromBag, move.fromSlot)
                    local to = find(current, move.toBag, move.toSlot)
                    if from.specialty then
                        assert.equal(move.fromBag, move.toBag, "an item left a specialty bag")
                    elseif to.specialty then
                        assert.is_true(Sort.Accepts(to.family, from.facts.itemFamily), "a bag got a wrong item")
                    end
                end)
                assert.same(before, totals(Sort, slots))
                assertInOrder(Sort, slots)
            end
        end
    end)

    describe("run:OnRefused", function()
        local run, slots

        -- Drives the run; the bags in `refusing` (set of bag IDs) refuse every item dropped into
        -- them from another bag.
        local function driveRefusing(action, refusing)
            for _ = 1, 200 do
                if action.type ~= "move" then
                    return action
                end
                local refusedMove
                for _, move in ipairs(action.moves) do
                    if refusing[move.toBag] and move.fromBag ~= move.toBag then
                        refusedMove = move
                        break
                    end
                    apply(slots, move)
                end
                if refusedMove then
                    action = run:OnRefused(slots, goodEnv(), refusedMove)
                else
                    action = run:OnSettled(slots, goodEnv())
                end
            end
            error("the run did not end")
        end

        before_each(function()
            run = Sort.NewRun()
            slots = join(
                bag(0, { { "JUNK", 30 }, herb(785, 4), { "QUEST", 10 }, herb(786), arrow() }),
                bag(1, { herb(785, 9), false, false }, HERBS),
                bag(2, { false, false }, QUIVER))
        end)

        it("for a merge across regions records the pair, drops the batch and plans on", function()
            local action = run:Start(slots, goodEnv())
            local move = action.moves[1]
            assert.same({ kind = "merge", fromBag = 0, fromSlot = 2, toBag = 1, toSlot = 1 }, move)
            local nextAction = run:OnRefused(slots, goodEnv(), move)
            assert.is_true(run.refused[Sort.RefusedKey(785, 1)])
            assert.is_true(run:IsActive())
            -- Planned on: the next move is another one, and is the new batch.
            assert.equal("move", nextAction.type)
            assert.same({ kind = "stow", fromBag = 0, fromSlot = 4, toBag = 1, toSlot = 2 }, nextAction.moves[1])
            assert.equal(nextAction.moves, run.moves)
            assert.is_false(run.settled)
        end)

        it("for a stow records the pair and plans on", function()
            slots = join(bag(0, { herb(786), { "QUEST", 10 } }), bag(1, { false }, HERBS))
            local action = run:Start(slots, goodEnv())
            assert.equal("stow", action.moves[1].kind)
            local nextAction = run:OnRefused(slots, goodEnv(), action.moves[1])
            assert.is_true(run.refused[Sort.RefusedKey(786, 1)])
            assert.same({ kind = "place", fromBag = 0, fromSlot = 2, toBag = 0, toSlot = 1 }, nextAction.moves[1])
        end)

        it("finishes when the refused move was the last thing to do", function()
            slots = join(bag(0, { herb(786) }), bag(1, { false }, HERBS))
            local action = run:Start(slots, goodEnv())
            assert.same({ type = "done" }, run:OnRefused(slots, goodEnv(), action.moves[1]))
            assert.is_false(run:IsActive())
        end)

        it("runs the Start checks first (step 1)", function()
            local action = run:Start(slots, goodEnv())
            assert.same({ type = "stop", reason = "COMBAT" },
                run:OnRefused(slots, goodEnv({ inCombat = true }), action.moves[1]))
            assert.is_false(run:IsActive())
        end)

        it("stops with STUCK at the step limit (step 5)", function()
            local action = run:Start(slots, goodEnv())
            run.limit = 1
            assert.same({ type = "stop", reason = "STUCK" }, run:OnRefused(slots, goodEnv(), action.moves[1]))
        end)

        it("for a merge inside one region still gives STUCK", function()
            slots = join(bag(0, { { "QUEST", 10 } }), bag(1, { herb(785, 9), herb(785, 3) }, HERBS))
            local action = run:Start(slots, goodEnv())
            assert.same({ kind = "merge", fromBag = 1, fromSlot = 2, toBag = 1, toSlot = 1 }, action.moves[1])
            assert.same({ type = "stop", reason = "STUCK" }, run:OnRefused(slots, goodEnv(), action.moves[1]))
        end)

        it("for a move it cannot find gives STUCK", function()
            run:Start(slots, goodEnv())
            assert.same({ type = "stop", reason = "STUCK" },
                run:OnRefused(slots, goodEnv(), { kind = "stow", fromBag = 9, fromSlot = 9, toBag = 1, toSlot = 2 }))
            run:Start(slots, goodEnv())
            assert.same({ type = "stop", reason = "STUCK" }, run:OnRefused(slots, goodEnv(), nil))
        end)

        it("the refused set is empty in a new run, after Stop and at done", function()
            assert.same({}, run.refused)
            local action = run:Start(slots, goodEnv())
            run:OnRefused(slots, goodEnv(), action.moves[1])
            assert.is_not_nil(next(run.refused))
            run:Stop("WINDOW")
            assert.same({}, run.refused)

            action = run:Start(slots, goodEnv())
            run:OnRefused(slots, goodEnv(), action.moves[1])
            run:Start(slots, goodEnv()) -- cancel
            assert.same({}, run.refused)
            -- The next click tries the bag once more.
            action = run:Start(slots, goodEnv())
            assert.equal(1, action.moves[1].toBag)

            run:Stop("CANCELLED")
            assert.same({ type = "done" }, driveRefusing(run:Start(slots, goodEnv()), { [1] = true }))
            assert.same({}, run.refused)
            assert.same({}, Sort.NewRun().refused)
        end)

        it("a run with a refusing bag ends with everything else sorted", function()
            local before = totals(Sort, slots)
            local last = driveRefusing(run:Start(slots, goodEnv()), { [1] = true })
            assert.same({ type = "done" }, last)
            assert.same(before, totals(Sort, slots))
            -- Nothing went into the herb bag; the arrows went into the quiver; the rest is in order.
            assert.same({ "0:1=10x1", "0:2=785x4", "0:3=786x20", "0:4=30x1", "0:5=0",
                "1:1=785x9", "1:2=0", "1:3=0", "2:1=2512x200", "2:2=0" }, arrangement(slots))
            assertInOrder(Sort, slots)
        end)
    end)
end)

describe("Sort order inside a group (full key)", function()
    local ns, Sort

    -- An occupied slot whose facts are given in full.
    local function one(bagID, index, category, id, o)
        return slot(bagID, index, category, facts(id, o), o and o.slotOpts)
    end

    -- Asserts a sorts before b and not the other way round.
    local function before(a, b)
        assert.is_true(Sort.Less(a, b))
        assert.is_false(Sort.Less(b, a))
    end

    before_each(function()
        ns = newNS()
        Sort = ns.Sort
    end)

    describe("Less", function()
        it("puts higher quality first", function()
            before(one(1, 1, "MISC", 500, { quality = 4 }), one(0, 1, "MISC", 100, { quality = 2 }))
            before(one(1, 1, "MISC", 500, { quality = 1 }), one(0, 1, "MISC", 100, { quality = 0 }))
        end)

        it("then the lower class ID", function()
            before(one(1, 1, "MISC", 500, { classID = 1 }), one(0, 1, "MISC", 100, { classID = 15 }))
        end)

        it("then the lower subclass ID", function()
            before(one(1, 1, "MISC", 500, { subclassID = 2 }), one(0, 1, "MISC", 100, { subclassID = 7 }))
        end)

        it("then the lower item ID", function()
            before(one(1, 1, "MISC", 100), one(0, 1, "MISC", 500))
        end)

        it("then the larger stack", function()
            before(one(1, 1, "MISC", 100, { count = 20, maxStack = 20 }),
                one(0, 1, "MISC", 100, { count = 3, maxStack = 20 }))
        end)

        it("each rule decides only when all earlier ones tie", function()
            -- Category beats quality.
            before(one(1, 1, "QUEST", 500, { quality = 0 }), one(0, 1, "JUNK", 100, { quality = 5 }))
            -- Quality beats class, subclass, item ID and count.
            before(one(1, 1, "MISC", 900, { quality = 3, classID = 15, subclassID = 9, count = 1, maxStack = 20 }),
                one(0, 1, "MISC", 100, { quality = 2, classID = 0, subclassID = 0, count = 20, maxStack = 20 }))
            -- Class beats subclass, item ID and count.
            before(one(1, 1, "MISC", 900, { classID = 3, subclassID = 9, count = 1, maxStack = 20 }),
                one(0, 1, "MISC", 100, { classID = 7, subclassID = 0, count = 20, maxStack = 20 }))
            -- Subclass beats item ID and count.
            before(one(1, 1, "MISC", 900, { subclassID = 1, count = 1, maxStack = 20 }),
                one(0, 1, "MISC", 100, { subclassID = 4, count = 20, maxStack = 20 }))
            -- Item ID beats count.
            before(one(1, 1, "MISC", 100, { count = 1, maxStack = 20 }),
                one(0, 1, "MISC", 900, { count = 20, maxStack = 20 }))
        end)

        it("orders two different items that tie on quality and kind by item ID", function()
            local a = one(0, 2, "EQUIPMENT", 2100, { quality = 3, classID = 4, subclassID = 2 })
            local b = one(0, 1, "EQUIPMENT", 2200, { quality = 3, classID = 4, subclassID = 2 })
            before(a, b)
        end)

        it("orders several copies of a pinned item by stack size", function()
            ns.Layout.PINNED_ITEMS = { 6948, 777 }
            before(one(1, 1, "MISC", 777, { count = 5, maxStack = 5 }),
                one(0, 1, "MISC", 777, { count = 2, maxStack = 5 }))
        end)

        it("pinned items ignore quality and kind (FR-007c)", function()
            ns.Layout.PINNED_ITEMS = { 6948, 777 }
            -- The pinned-list order decides, not quality or class.
            before(one(1, 1, "MISC", 6948, { quality = 1, classID = 15 }),
                one(0, 1, "MISC", 777, { quality = 5, classID = 0 }))
            -- Copies of one pinned item: only the stack size counts.
            before(one(1, 1, "MISC", 777, { quality = 0, classID = 15, subclassID = 9, count = 4, maxStack = 5 }),
                one(0, 1, "MISC", 777, { quality = 5, classID = 0, subclassID = 0, count = 3, maxStack = 5 }))
        end)

        it("never reads a name: facts that differ only in link or name text compare equal (FR-007a)", function()
            local a = one(0, 1, "MISC", 100, { link = "|Hitem:100|h[Zzz Яблоко]|h" })
            local b = one(0, 2, "MISC", 100, { link = "|Hitem:100|h[Aaa Apple]|h" })
            a.facts.name, b.facts.name = "Яблоко", "Apple"
            -- Only bag order tells them apart, whichever text each one carries.
            before(a, b)
            a.facts.link, b.facts.link = b.facts.link, a.facts.link
            a.facts.name, b.facts.name = b.facts.name, a.facts.name
            before(a, b)
            -- A text field that cannot be compared proves it is not looked at.
            local poison = setmetatable({}, { __lt = function() error("a name was compared") end,
                __eq = function() error("a name was compared") end })
            a.facts.link, a.facts.name, b.facts.link, b.facts.name = poison, poison, poison, poison
            assert.has_no.errors(function() before(a, b) end)
        end)

        it("stays a strict order", function()
            local list = {
                one(0, 1, "MISC", 100, { quality = 2 }), one(0, 2, "MISC", 100, { quality = 2 }),
                one(0, 3, "QUEST", 6948), one(0, 4, "JUNK", 30, { count = 3, maxStack = 5 }),
                one(1, 1, "JUNK", 30, { count = 5, maxStack = 5 }),
            }
            for _, a in ipairs(list) do
                assert.is_false(Sort.Less(a, a))
                for _, b in ipairs(list) do
                    if a ~= b then
                        assert.are_not.equal(Sort.Less(a, b), Sort.Less(b, a))
                    end
                end
            end
        end)
    end)

    -- A mixed set of one category and a few others: { category, itemID, opts }.
    local SET = {
        { "EQUIPMENT", 2100, { quality = 2, classID = 4, subclassID = 1 } },
        { "EQUIPMENT", 2101, { quality = 4, classID = 2, subclassID = 7 } },
        { "EQUIPMENT", 2102, { quality = 2, classID = 2, subclassID = 7 } },
        { "EQUIPMENT", 2103, { quality = 2, classID = 2, subclassID = 0 } },
        { "EQUIPMENT", 2099, { quality = 2, classID = 2, subclassID = 7 } },
        { "CONSUMABLE", 858, { quality = 1, classID = 0, subclassID = 1, count = 5, maxStack = 5 } },
        { "CONSUMABLE", 858, { quality = 1, classID = 0, subclassID = 1, count = 5, maxStack = 5 } },
        { "CONSUMABLE", 858, { quality = 1, classID = 0, subclassID = 1, count = 2, maxStack = 5 } },
        { "CONSUMABLE", 4536, { quality = 1, classID = 0, subclassID = 5, count = 20, maxStack = 20 } },
        { "MISC", 6948 },
        { "JUNK", 30, { quality = 0 } },
        { "QUEST", 10 },
    }

    -- The set, in the order given by `order` (indexes into SET; 0 = an empty slot), in bags of 5.
    local function arrange(order, o)
        local out = {}
        for i, index in ipairs(order) do
            local bagID, at = math.floor((i - 1) / 5), (i - 1) % 5 + 1
            local def = SET[index]
            if def then
                -- Fresh facts per slot: the simulation changes them.
                local opts = {}
                for k, v in pairs(def[3] or {}) do
                    opts[k] = v
                end
                out[i] = slot(bagID, at, def[1], facts(def[2], opts), o)
            else
                out[i] = slot(bagID, at, nil, nil, o)
            end
        end
        return out
    end

    -- The contents in slot order, without the positions.
    local function contents(slots)
        local out = {}
        for i, s in ipairs(slots) do
            out[i] = s.facts and (s.facts.itemID .. "x" .. s.facts.count) or "0"
        end
        return out
    end

    it("orders a known set by the rules (the target order)", function()
        local slots = arrange({ 1, 2, 3, 0, 4, 5, 6, 7, 8, 9, 10, 0, 11, 12 })
        sortAll(Sort, slots)
        -- Hearthstone; Quest; Equipment: the epic first, then class 2 before class 4, subclass 0
        -- before 7, the lower item ID first; Consumables: subclass 1 before 5, full stacks before
        -- the partial one; Junk; empty slots last.
        assert.same({ "6948x1", "10x1", "2101x1", "2103x1", "2099x1", "2102x1", "2100x1",
            "858x5", "858x5", "858x2", "4536x20", "30x1", "0", "0" }, contents(slots))
    end)

    it("the same items in 3 different starting arrangements end in the same arrangement (SC-008)", function()
        local results = {}
        for i, order in ipairs({
            { 1, 2, 3, 0, 4, 5, 6, 7, 8, 9, 10, 0, 11, 12 },
            { 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0, 0 },
            { 0, 7, 3, 12, 0, 9, 1, 6, 11, 4, 8, 2, 10, 5 },
        }) do
            local slots = arrange(order)
            sortAll(Sort, slots)
            results[i] = contents(slots)
        end
        assert.same(results[1], results[2])
        assert.same(results[1], results[3])
        assert.equal(14, #results[1])
    end)

    it("uses the same key in a specialty region as in the general region (FR-005b, FR-007e)", function()
        local general = arrange({ 9, 8, 7, 6, 5, 4, 3, 2, 1, 0 })
        local special = arrange({ 9, 8, 7, 6, 5, 4, 3, 2, 1, 0 }, { specialty = true, family = 8 })
        -- One specialty bag: give every slot the same bag ID so it is one region.
        for i, s in ipairs(special) do
            s.bag, s.slot = 1, i
        end
        sortAll(Sort, general)
        sortAll(Sort, special)
        assert.same(contents(general), contents(special))
    end)

    it("after a run every neighbouring pair inside each part of every group follows the rules (SC-007)", function()
        -- Checked against the rules written out here, not against Sort.Less.
        local CATEGORY = { QUEST = 1, EQUIPMENT = 2, CONSUMABLE = 3, CRAFTING = 4, MISC = 5, JUNK = 6 }
        local function key(s)
            local f = s.facts
            if f.itemID == 6948 then
                return { 0, 0, 0, 0, 0, 0, -f.count }
            end
            return { 1, CATEGORY[s.category], -f.quality, f.classID, f.subclassID, f.itemID, -f.count }
        end
        local function notAfter(a, b)
            local ka, kb = key(a), key(b)
            for i = 1, #ka do
                if ka[i] ~= kb[i] then
                    return ka[i] < kb[i]
                end
            end
            return true
        end
        local cats = { "QUEST", "EQUIPMENT", "CONSUMABLE", "CRAFTING", "MISC", "JUNK" }
        for seed = 1, 10 do
            local state = seed * 7919
            local function rnd(n)
                state = (state * 1103515245 + 12345) % 2147483648
                return state % n + 1
            end
            local function list(n)
                local out = {}
                for i = 1, n do
                    if rnd(6) == 1 then
                        out[i] = false
                    elseif rnd(15) == 1 then
                        out[i] = { "MISC", 6948 }
                    else
                        local c = rnd(6)
                        local max = ({ 1, 5, 20 })[rnd(3)]
                        -- Item IDs fix the kind, as in the game: one ID, one quality and class.
                        local id = c * 1000 + rnd(5)
                        out[i] = { cats[c], id, { quality = id % 4, classID = id % 3, subclassID = id % 2,
                            count = rnd(max), maxStack = max } }
                    end
                end
                return out
            end
            local slots = join(bag(0, list(12)), bag(1, list(8), { specialty = true, family = 8 }),
                bag(2, list(12)), bag(3, list(6), { specialty = true, family = 32 }))
            local sum = totals(Sort, slots)
            sortAll(Sort, slots)
            assert.same(sum, totals(Sort, slots))
            local last = {}
            for _, s in ipairs(slots) do
                local region = s.specialty and ("bag" .. s.bag) or "general"
                local prev = last[region]
                if prev and s.facts then
                    assert.is_table(prev.facts, "an empty slot precedes an item")
                    assert.is_true(notAfter(prev, s), "two neighbours break the rules (seed " .. seed .. ")")
                end
                last[region] = s
            end
        end
    end)

    it("when a full and a partial stack of one item must trade places, from is the larger stack", function()
        local slots = bag(0, { { "MISC", 40, { count = 5, maxStack = 20 } }, { "JUNK", 30 },
            { "MISC", 40, { count = 20, maxStack = 20 } } })
        local moves, reason = Sort.NextMoves(slots)
        assert.is_nil(reason)
        -- One partial stack only, so nothing is merged; the full stack is picked up and dropped
        -- on the partial one, which the game turns into an exchange of the counts (gate G6).
        assert.same({ { kind = "place", fromBag = 0, fromSlot = 3, toBag = 0, toSlot = 1 } }, moves)
        sortAll(Sort, slots)
        assert.same({ "0:1=40x20", "0:2=40x5", "0:3=30x1" }, arrangement(slots))
    end)
end)

-- T038 (S4 fix): the reagent bag reports bag family 0 on the client. It is a specialty bag told
-- by `slot.reagentBag`, and it takes an item only when `facts.isReagent == true`.
describe("Sort reagent bag", function()
    local Sort

    local REAGENTS = { specialty = true, family = 0, reagentBag = true }

    -- A crafting reagent as the client reports it: a bag family of some profession bag and the
    -- reagent flag.
    local function dust(id, count)
        return { "CRAFTING", id, { count = count or 20, maxStack = 20, itemFamily = 64, isReagent = true } }
    end

    -- An item with a profession-bag family that is not a reagent (an enchanting rod, a seed).
    local function rod(id)
        return { "CRAFTING", id, { itemFamily = 64, isReagent = false } }
    end

    before_each(function()
        Sort = newNS().Sort
    end)

    it("is a region of its own: sorted bags plan no move (S4)", function()
        local slots = join(
            bag(0, { { "QUEST", 10 }, { "JUNK", 30 }, false }),
            bag(5, { dust(500), dust(501), false, false }, REAGENTS))
        local moves, reason = Sort.NextMoves(slots, 1)
        assert.is_nil(reason)
        assert.same({}, moves)
    end)

    it("never places a general item into the reagent bag, also when the general bags are full", function()
        local slots = join(
            bag(0, { { "JUNK", 30 }, { "QUEST", 10 }, rod(700) }),
            bag(5, { false, dust(500), false }, REAGENTS))
        sortAll(Sort, slots, 1, nil, function(move)
            assert.equal(move.fromBag, move.toBag)
        end)
        assert.same({ "0:1=10x1", "0:2=700x1", "0:3=30x1", "5:1=500x20", "5:2=0", "5:3=0" },
            arrangement(slots))
    end)

    it("nothing leaves the reagent bag", function()
        local slots = join(
            bag(0, { false, false, { "QUEST", 10 } }),
            bag(5, { dust(501), { "JUNK", 30, { isReagent = true } }, dust(500) }, REAGENTS))
        sortAll(Sort, slots, 1, nil, function(move)
            assert.equal(move.fromBag, move.toBag)
        end)
        assert.same({ "0:1=10x1", "0:2=0", "0:3=0", "5:1=500x20", "5:2=501x20", "5:3=30x1" },
            arrangement(slots))
    end)

    it("stows reagents from the general bags while it has room", function()
        local slots = join(
            bag(0, { dust(500), { "QUEST", 10 }, dust(501), dust(502) }),
            bag(5, { false, false }, REAGENTS))
        local moves = Sort.NextMoves(slots, 1)
        assert.same({ { kind = "stow", fromBag = 0, fromSlot = 1, toBag = 5, toSlot = 1 } }, moves)
        sortAll(Sort, slots)
        assert.same({ "0:1=10x1", "0:2=502x20", "0:3=0", "0:4=0", "5:1=500x20", "5:2=501x20" },
            arrangement(slots))
    end)

    it("goes by the reagent flag, not by the item family", function()
        local slots = join(
            bag(0, { rod(700), { "CRAFTING", 701, { itemFamily = 64 } },
                { "CRAFTING", 702, { itemFamily = 0, isReagent = true } },
                { "CRAFTING", 703, { isReagent = 1 } } }),
            bag(5, { false, false, false }, REAGENTS))
        sortAll(Sort, slots, 1, nil, function(move)
            if move.toBag == 5 then
                assert.equal(702, find(slots, move.fromBag, move.fromSlot).facts.itemID)
            end
        end)
        assert.same({ "0:1=700x1", "0:2=701x1", "0:3=703x1", "0:4=0", "5:1=702x1", "5:2=0", "5:3=0" },
            arrangement(slots))
    end)

    it("a family bag does not take an item for its reagent flag alone", function()
        local slots = join(
            bag(0, { { "CRAFTING", 702, { itemFamily = 0, isReagent = true } } }),
            bag(1, { false }, { specialty = true, family = 64 }))
        assert.same({}, (Sort.NextMoves(slots, 1)))
    end)

    it("merges a general partial stack onto a partial stack in the reagent bag, never the reverse", function()
        local slots = join(
            bag(0, { dust(500, 15) }),
            bag(5, { dust(500, 3) }, REAGENTS))
        local moves = Sort.NextMoves(slots, 1)
        assert.same({ { kind = "merge", fromBag = 0, fromSlot = 1, toBag = 5, toSlot = 1 } }, moves)
        sortAll(Sort, slots)
        assert.same({ "0:1=0", "5:1=500x18" }, arrangement(slots))
    end)

    it("a family bag earlier in bag order gets the reagent first", function()
        local slots = join(
            bag(0, { dust(500) }),
            bag(2, { false }, { specialty = true, family = 64 }),
            bag(5, { false }, REAGENTS))
        assert.same({ { kind = "stow", fromBag = 0, fromSlot = 1, toBag = 2, toSlot = 1 } },
            (Sort.NextMoves(slots, 1)))
    end)

    it("a refused stow into the reagent bag is left out", function()
        local slots = join(
            bag(0, { dust(500), dust(501) }),
            bag(5, { false, false }, REAGENTS))
        local refused = { [Sort.RefusedKey(500, 5)] = true }
        sortAll(Sort, slots, 1, refused)
        assert.same({ "0:1=500x20", "0:2=0", "5:1=501x20", "5:2=0" }, arrangement(slots))
    end)

    it("a run remembers a refused stow into the reagent bag and carries on", function()
        local slots = join(
            bag(0, { dust(500), { "JUNK", 30 }, { "QUEST", 10 } }),
            bag(5, { false }, REAGENTS))
        local run = Sort.NewRun()
        local action = run:Start(slots, goodEnv())
        assert.equal("move", action.type)
        assert.equal("stow", action.moves[1].kind)
        action = run:OnRefused(slots, goodEnv(), action.moves[1])
        assert.equal("move", action.type)
        assert.equal("place", action.moves[1].kind)
        assert.equal(0, action.moves[1].toBag)
    end)
end)

-- A run with a job (008): contracts/empty-bag.md § ns.Sort, data-model.md § Run and § Job.
describe("Sort.NewRun with a job", function()
    local Sort, run, slots, job

    local CLICKED = 1

    -- A small stand-in for ns.Empty.NewJob: each item of bag 1 goes into the first free slot
    -- elsewhere that has not refused it. Outcome returns what the test puts in job.outcome.
    local function stubJob()
        local stub = { stepFactor = 12, outcome = "done", asked = 0, judged = 0 }
        function stub.RefusedKey(move)
            return move.fromSlot .. ">" .. move.toBag
        end
        function stub.Outcome()
            stub.judged = stub.judged + 1
            return stub.outcome
        end
        function stub.NextMoves(current, refused)
            stub.asked = stub.asked + 1
            if stub.reason then
                return {}, stub.reason
            end
            for _, from in ipairs(current) do
                if from.bag == CLICKED and from.facts then
                    for _, to in ipairs(current) do
                        local move = { kind = "free", fromBag = from.bag, fromSlot = from.slot,
                            toBag = to.bag, toSlot = to.slot }
                        if to.bag ~= CLICKED and not to.keyring and not to.facts
                            and not refused[stub.RefusedKey(move)] then
                            if from.facts.locked or to.locked then
                                return {}, "LOCKED"
                            end
                            return { move }
                        end
                    end
                end
            end
            return {}
        end
        return stub
    end

    local function env(o)
        local out = goodEnv({ spellWaiting = false })
        for k, v in pairs(o or {}) do
            out[k] = v
        end
        return out
    end

    -- An env whose spellWaiting is nil: the client cannot tell.
    local function cannotTell()
        return goodEnv()
    end

    local function start()
        local action = run:Start(slots, env(), job)
        assert.equal("move", action.type)
        return action.moves[1]
    end

    local function lockSource(index, locked)
        find(slots, CLICKED, index).facts.locked = locked
    end

    before_each(function()
        Sort = newNS().Sort
        run = Sort.NewRun()
        job = stubJob()
        slots = join(
            bag(0, { false, false }),
            bag(1, { { "JUNK", 30 }, { "QUEST", 10 } }),
            bag(2, { false }))
    end)

    describe("Start", function()
        it("asks the job's planner and limits the steps with job.stepFactor", function()
            assert.same({ kind = "free", fromBag = 1, fromSlot = 1, toBag = 0, toSlot = 1 }, start())
            assert.equal(1, job.asked)
            assert.equal(1, run.steps)
            assert.equal(60, run.limit)
        end)

        it("stops with STUCK at the job's step limit", function()
            job.stepFactor = 0.2
            apply(slots, start())
            assert.same({ type = "stop", reason = "STUCK" }, run:OnSettled(slots, env()))
        end)

        it("checks for a waiting spell, after the other checks", function()
            assert.same({ type = "stop", reason = "SPELL" },
                run:Start(slots, env({ spellWaiting = true }), job))
            assert.same({ type = "stop", reason = "UNAVAILABLE" }, run:Start(slots, cannotTell(), job))
            assert.same({ type = "stop", reason = "COMBAT" },
                run:Start(slots, env({ spellWaiting = true, inCombat = true }), job))
            assert.equal(0, job.asked)
            assert.is_false(run:IsActive())
        end)

        it("checks for a waiting spell also when there is nothing to move", function()
            slots = bag(0, { false })
            assert.same({ type = "stop", reason = "SPELL" },
                run:Start(slots, env({ spellWaiting = true }), job))
            assert.same({ type = "done" }, run:Start(slots, env(), job))
        end)

        it("while WAITING cancels, whichever kind of run and click", function()
            for _, first in ipairs({ "sort", "emptying" }) do
                for _, second in ipairs({ "sort", "emptying" }) do
                    local action = run:Start(slots, env(), first == "emptying" and job or nil)
                    assert.equal("move", action.type, first)
                    assert.same({ type = "stop", reason = "CANCELLED" },
                        run:Start(slots, env(), second == "emptying" and stubJob() or nil),
                        first .. ", then " .. second)
                    assert.is_false(run:IsActive())
                end
            end
        end)

        it("a later sort inherits nothing from an emptying", function()
            start()
            run:Stop("WINDOW")
            local action = run:Start(slots, goodEnv())
            assert.equal("place", action.moves[1].kind)
            assert.equal(1, job.asked)
            assert.equal(15, run.limit)
            assert.same({ type = "stop", reason = "TIMEOUT" }, run:OnTimeout(slots, goodEnv()))
            assert.equal(0, job.judged)
        end)
    end)

    describe("a waiting spell during the run", function()
        it("stops before the next move", function()
            apply(slots, start())
            assert.same({ type = "stop", reason = "SPELL" },
                run:OnSettled(slots, env({ spellWaiting = true })))
            assert.is_false(run:IsActive())
        end)

        it("stops with UNAVAILABLE when the client cannot tell", function()
            apply(slots, start())
            assert.same({ type = "stop", reason = "UNAVAILABLE" }, run:OnSettled(slots, cannotTell()))
        end)

        it("stops while waiting for a lock", function()
            lockSource(1, true)
            assert.same({ type = "wait", locked = true }, run:Start(slots, env(), job))
            assert.same({ type = "stop", reason = "SPELL" },
                run:OnSettled(slots, env({ spellWaiting = true })))
        end)

        it("wins over NOT_READY", function()
            apply(slots, start())
            job.reason = "NOT_READY"
            assert.same({ type = "stop", reason = "SPELL" },
                run:OnSettled(slots, env({ spellWaiting = true })))
            job.reason = nil
            slots = join(bag(0, { false }), bag(1, { { "JUNK", 30 } }))
            apply(slots, start())
            job.reason = "NOT_READY"
            assert.same({ type = "stop", reason = "NOT_READY" }, run:OnSettled(slots, env()))
        end)

        it("is silent when nothing is left to move", function()
            slots = join(bag(0, { false }), bag(1, { { "JUNK", 30 } }))
            apply(slots, start())
            assert.same({ type = "done" }, run:OnSettled(slots, env({ spellWaiting = true })))
        end)

        it("stops after a refused move, before the next one", function()
            local move = start()
            assert.same({ type = "stop", reason = "SPELL" },
                run:OnRefused(slots, env({ spellWaiting = true }), move))
            start()
            job.outcome = "unchanged"
            assert.same({ type = "stop", reason = "SPELL" },
                run:OnTimeout(slots, env({ spellWaiting = true })))
        end)

        it("is never read by a sort", function()
            local strict = setmetatable(goodEnv(), { __index = function(_, key)
                assert.are_not.equal("spellWaiting", key)
            end })
            local action = run:Start(slots, strict)
            assert.equal("move", action.type)
            apply(slots, action.moves[1])
            assert.equal("done", drive(run, slots, strict, run:OnSettled(slots, strict)).type)
        end)
    end)

    describe("a settled move, by job.Outcome", function()
        it("is not judged before the flush and the unlock", function()
            local move = start()
            assert.same({ type = "wait" }, run:OnLock(slots, env(), move.fromBag, move.fromSlot, false))
            lockSource(1, true)
            assert.same({ type = "wait" }, run:OnSettled(slots, env()))
            assert.equal(0, job.judged)
        end)

        it("done plans the next move", function()
            apply(slots, start())
            local action = run:OnSettled(slots, env())
            assert.equal(2, action.moves[1].fromSlot)
            assert.equal(1, job.judged)
        end)

        for _, outcome in ipairs({ "unchanged", "partial" }) do
            it(outcome .. " waits", function()
                start()
                job.outcome = outcome
                local token = run.token
                assert.same({ type = "wait" }, run:OnSettled(slots, env()))
                assert.equal(token, run.token)
                assert.is_true(run:IsActive())
            end)
        end

        it("refused remembers the move and plans on", function()
            local move = start()
            job.outcome = "refused"
            local action = run:OnSettled(slots, env())
            assert.is_true(run.refused[job.RefusedKey(move)])
            assert.same({ kind = "free", fromBag = 1, fromSlot = 1, toBag = 2, toSlot = 1 }, action.moves[1])
            assert.equal(action.moves, run.moves)
        end)

        it("changed stops with CHANGED", function()
            start()
            job.outcome = "changed"
            assert.same({ type = "stop", reason = "CHANGED" }, run:OnSettled(slots, env()))
        end)

        it("is not asked when a slot outside the move changed", function()
            apply(slots, start())
            find(slots, 2, 1).facts = facts(77)
            assert.same({ type = "stop", reason = "CHANGED" }, run:OnSettled(slots, env()))
            assert.equal(0, job.judged)
        end)
    end)

    describe("OnRefused", function()
        it("remembers a move into an ordinary bag and goes on until done", function()
            local action = run:Start(slots, env(), job)
            local n = 0
            while action.type == "move" do
                assert.is_true(n < 10)
                n = n + 1
                action = run:OnRefused(slots, env(), action.moves[1])
            end
            -- Two items, three free slots in two bags: each item is refused once by each bag.
            assert.equal(4, n)
            assert.same({ type = "done" }, action)
            assert.same({}, run.refused)
        end)

        it("keeps the start checks, the step limit and STUCK for no move", function()
            local move = start()
            assert.same({ type = "stop", reason = "COMBAT" },
                run:OnRefused(slots, env({ inCombat = true }), move))
            move = start()
            run.limit = 1
            assert.same({ type = "stop", reason = "STUCK" }, run:OnRefused(slots, env(), move))
            start()
            assert.same({ type = "stop", reason = "STUCK" }, run:OnRefused(slots, env(), nil))
        end)
    end)

    describe("OnTimeout", function()
        it("waits when idle", function()
            assert.same({ type = "wait" }, run:OnTimeout(slots, env()))
        end)

        it("always gives TIMEOUT for a sort", function()
            run:Start(slots, goodEnv())
            assert.same({ type = "stop", reason = "TIMEOUT" }, run:OnTimeout(slots, goodEnv()))
            assert.is_false(run:IsActive())
        end)

        it("gives TIMEOUT with no move out", function()
            lockSource(1, true)
            run:Start(slots, env(), job)
            assert.same({ type = "stop", reason = "TIMEOUT" }, run:OnTimeout(slots, env()))
            assert.equal(0, job.judged)
        end)

        it("runs the start checks first", function()
            start()
            assert.same({ type = "stop", reason = "CURSOR" },
                run:OnTimeout(slots, env({ cursorBusy = true })))
        end)

        it("gives CHANGED for a slot outside the move", function()
            start()
            find(slots, 2, 1).facts = facts(77)
            assert.same({ type = "stop", reason = "CHANGED" }, run:OnTimeout(slots, env()))
        end)

        it("gives TIMEOUT when a slot of the move is locked", function()
            start()
            lockSource(1, true)
            assert.same({ type = "stop", reason = "TIMEOUT" }, run:OnTimeout(slots, env()))
        end)

        for _, outcome in ipairs({ "done", "partial", "refused", "changed" }) do
            it("gives TIMEOUT for " .. outcome, function()
                start()
                job.outcome = outcome
                assert.same({ type = "stop", reason = "TIMEOUT" }, run:OnTimeout(slots, env()))
            end)
        end

        it("counts an unchanged, unlocked move as refused and goes on", function()
            local move = start()
            job.outcome = "unchanged"
            local token = run.token
            local action = run:OnTimeout(slots, env())
            assert.is_true(run.refused[job.RefusedKey(move)])
            assert.equal(2, action.moves[1].toBag)
            assert.are_not.equal(token, run.token)
        end)
    end)

    describe("a refused move dropped while the next one is locked", function()
        -- The wait has a watchdog of its own, armed once (FR-010).
        local function assertOwnWait(action, token)
            assert.same({ type = "wait", locked = true }, action)
            assert.are_not.equal(token, run.token)
            assert.same({}, run.moves)
            local waiting = run.token
            assert.same({ type = "wait" }, run:OnSettled(slots, env()))
            assert.equal(waiting, run.token)
            assert.same({ type = "stop", reason = "TIMEOUT" }, run:OnTimeout(slots, env()))
        end

        it("after OnRefused", function()
            local move = start()
            lockSource(1, true)
            local token = run.token
            assertOwnWait(run:OnRefused(slots, env(), move), token)
        end)

        for _, path in ipairs({ { "a refused outcome", "refused", "OnSettled" },
            { "OnTimeout", "unchanged", "OnTimeout" } }) do
            it("after " .. path[1], function()
                start()
                job.outcome = path[2]
                -- The next move is into 2:1, which is no part of the refused one.
                find(slots, 2, 1).locked = true
                local token = run.token
                assertOwnWait(run[path[3]](run, slots, env()), token)
            end)
        end

        it("goes on at the unlock", function()
            local move = start()
            lockSource(1, true)
            run:OnRefused(slots, env(), move)
            lockSource(1, false)
            assert.equal("move", run:OnLock(slots, env(), 1, 1, false).type)
        end)

        it("leaves a sort's wait without one", function()
            slots = join(
                bag(0, { { "CRAFTING", 786, { itemFamily = 32 } }, { "QUEST", 10 } }),
                bag(1, { false }, { specialty = true, family = 32 }))
            local action = run:Start(slots, goodEnv())
            assert.equal("stow", action.moves[1].kind)
            find(slots, 0, 2).facts.locked = true
            local token = run.token
            assert.same({ type = "wait" }, run:OnRefused(slots, goodEnv(), action.moves[1]))
            assert.equal(token, run.token)
        end)
    end)
end)
