-- Spec for Logic/Empty.lua (008): the emptying planner, the judgement of a move and whole runs
-- through the real run of Logic/Sort.lua.
-- See specs/008-shift-right-click-empty-bag/contracts/empty-bag.md § ns.Empty, data-model.md and
-- research R4, R5.
local load = require("tests.helpers.load").load

local function newNS()
    local ns = {}
    load("Logic/Sort.lua", ns)
    load("Logic/Empty.lua", ns)
    return ns
end

local function facts(itemID, o)
    o = o or {}
    return {
        itemID = itemID,
        count = o.count or 1,
        maxStack = o.maxStack or 1,
        itemFamily = o.itemFamily,
        isReagent = o.isReagent,
        locked = o.locked and true or false,
    }
end

local function stack(itemID, count, o)
    o = o or {}
    o.count, o.maxStack = count, o.maxStack or 20
    return facts(itemID, o)
end

-- A BagSlot record. `f` is nil for an empty slot.
local function slot(bag, index, f, o)
    o = o or {}
    return {
        bag = bag,
        slot = index,
        facts = f,
        specialty = o.specialty and true or false,
        family = o.family or 0,
        keyring = o.keyring and true or false,
        reagentBag = o.reagentBag and true or false,
    }
end

local SOUL = { specialty = true, family = 4 }
local REAGENT = { specialty = true, family = 0, reagentBag = true }
local KEYRING = { specialty = true, family = 256, keyring = true }

-- The one move, written "from>to kind", and the reason.
local function planned(ns, slots, bag, refused, knowsFamily)
    local moves, reason = ns.Empty.NextMoves(slots, bag, refused, knowsFamily ~= false)
    assert.is_true(#moves <= 1)
    local m = moves[1]
    if not m then
        return nil, reason
    end
    return ("%d:%d>%d:%d %s"):format(m.fromBag, m.fromSlot, m.toBag, m.toSlot, m.kind), reason
end

local function refuse(ns, ...)
    local set = {}
    for _, p in ipairs({ ... }) do
        set[ns.Empty.RefusedKey(p[1], p[2], p[3])] = true
    end
    return set
end

describe("Empty.Count", function()
    local ns

    before_each(function()
        ns = newNS()
    end)

    it("gives occupied and total slots of one bag", function()
        local slots = { slot(0, 1, facts(1)), slot(1, 1, facts(2)), slot(1, 2), slot(1, 3, facts(3)) }
        assert.same({ 2, 3 }, { ns.Empty.Count(slots, 1) })
        assert.same({ 1, 1 }, { ns.Empty.Count(slots, 0) })
    end)

    it("gives total 0 for a slot without a bag and for bad input", function()
        assert.same({ 0, 0 }, { ns.Empty.Count({ slot(0, 1) }, 3) })
        assert.same({ 0, 0 }, { ns.Empty.Count(nil, 1) })
        assert.same({ 0, 0 }, { ns.Empty.Count({ false, 7 }, 1) })
    end)
end)

describe("Empty.EmptySize", function()
    local ns

    before_each(function()
        ns = newNS()
    end)

    it("gives the number of slots of an ordinary bag without any item", function()
        local slots = { slot(0, 1), slot(0, 2), slot(1, 1, facts(1)), slot(2, 1), slot(2, 2), slot(2, 3) }
        assert.equal(3, ns.Empty.EmptySize(slots, 2))
        assert.equal(2, ns.Empty.EmptySize(slots, 0)) -- the backpack
    end)

    it("gives nil for a bag that holds one item", function()
        local slots = { slot(1, 1), slot(1, 2, facts(1)), slot(1, 3) }
        assert.is_nil(ns.Empty.EmptySize(slots, 1))
    end)

    it("gives nil for a specialty bag, a reagent bag and the keyring, empty as they are", function()
        local slots = {
            slot(1, 1, nil, SOUL), slot(5, 1, nil, REAGENT), slot(-2, 1, nil, KEYRING),
            slot(2, 1), slot(2, 2, nil, { specialty = true }), slot(3, 1, nil, { keyring = true }),
        }
        for _, bag in ipairs({ 1, 5, -2, 2, 3 }) do
            assert.is_nil(ns.Empty.EmptySize(slots, bag), "bag " .. bag)
        end
    end)

    it("gives nil when there is no such bag", function()
        assert.is_nil(ns.Empty.EmptySize({ slot(0, 1) }, 3))
        assert.is_nil(ns.Empty.EmptySize({}, 0))
    end)

    it("never errors on malformed input", function()
        assert.is_nil(ns.Empty.EmptySize(nil, 1))
        assert.is_nil(ns.Empty.EmptySize(7, 1))
        assert.is_nil(ns.Empty.EmptySize({ false, 7, "x", {} }, 1))
        assert.is_nil(ns.Empty.EmptySize({ slot(1, 1) }, nil))
        assert.is_nil(ns.Empty.EmptySize({ {} }, nil))
        assert.equal(1, ns.Empty.EmptySize({ false, slot(1, 1), 7 }, 1))
    end)
end)

describe("Empty.NextMoves", function()
    local ns

    before_each(function()
        ns = newNS()
    end)

    it("tops up a partial stack before any free slot", function()
        local slots = {
            slot(0, 1), slot(1, 1, stack(7, 5, { itemFamily = 0 })),
            slot(2, 1, nil, SOUL), slot(2, 2, stack(7, 19), SOUL),
        }
        assert.equal("1:1>2:2 merge", (planned(ns, slots, 1)))
    end)

    it("then takes a free slot of a specialty bag that accepts the item", function()
        local slots = {
            slot(0, 1), slot(1, 1, facts(7, { itemFamily = 4 })), slot(2, 1, nil, SOUL),
        }
        assert.equal("1:1>2:1 free", (planned(ns, slots, 1)))
        slots[2].facts.itemFamily = 8
        assert.equal("1:1>0:1 free", (planned(ns, slots, 1)))
    end)

    it("gives a reagent bag the client's reagents, and nothing else", function()
        local slots = { slot(0, 1), slot(1, 1, facts(7, { isReagent = true })), slot(5, 1, nil, REAGENT) }
        assert.equal("1:1>5:1 free", (planned(ns, slots, 1)))
        slots[2].facts.isReagent = false
        assert.equal("1:1>0:1 free", (planned(ns, slots, 1)))
        slots[1] = slot(0, 1, facts(9))
        local move, reason = planned(ns, slots, 1)
        assert.is_nil(move)
        assert.is_nil(reason)
    end)

    it("takes the first destination in bag order within each step", function()
        local slots = {
            slot(0, 1), slot(0, 2, stack(7, 2)), slot(1, 1, stack(7, 5)), slot(2, 1, stack(7, 1)),
        }
        assert.equal("1:1>0:2 merge", (planned(ns, slots, 1)))
        slots[2].facts = stack(7, 20)
        assert.equal("1:1>2:1 merge", (planned(ns, slots, 1)))
        slots[4].facts = nil
        assert.equal("1:1>2:1 free", (planned(ns, slots, 1)))
        local special = {
            slot(1, 1, facts(7, { itemFamily = 4 })), slot(2, 1, nil, SOUL), slot(3, 1, nil, SOUL),
        }
        assert.equal("1:1>2:1 free", (planned(ns, special, 1)))
    end)

    -- Research R10: for a free ordinary slot the backpack (bag 0) comes after all other bags.
    describe("the backpack last", function()
        it("takes another ordinary bag's free slot before the backpack's, also a later bag", function()
            local slots = { slot(0, 1), slot(1, 1, facts(7)), slot(4, 1) }
            assert.equal("1:1>4:1 free", (planned(ns, slots, 1)))
            slots = { slot(0, 1), slot(1, 1), slot(2, 1, facts(7)) }
            assert.equal("2:1>1:1 free", (planned(ns, slots, 2)))
        end)

        it("takes the backpack when it is the only one left, until it is full", function()
            local slots = {
                slot(0, 1), slot(0, 2), slot(1, 1, facts(7)), slot(1, 2, facts(8)), slot(1, 3, facts(9)),
                slot(2, 1, facts(5)),
            }
            assert.equal("1:1>0:1 free", (planned(ns, slots, 1)))
            slots[1].facts, slots[3].facts = facts(7), nil
            assert.equal("1:2>0:2 free", (planned(ns, slots, 1)))
            slots[2].facts, slots[4].facts = facts(8), nil
            local move, reason = planned(ns, slots, 1)
            assert.is_nil(move)
            assert.is_nil(reason)
        end)

        it("takes the backpack when every other ordinary bag refused a free slot", function()
            local slots = { slot(0, 1), slot(1, 1, facts(7)), slot(2, 1), slot(3, 1) }
            assert.equal("1:1>3:1 free", (planned(ns, slots, 1, refuse(ns, { 7, 2, "free" }))))
            assert.equal("1:1>0:1 free",
                (planned(ns, slots, 1, refuse(ns, { 7, 2, "free" }, { 7, 3, "free" }))))
            local move = planned(ns, slots, 1,
                refuse(ns, { 7, 0, "free" }, { 7, 2, "free" }, { 7, 3, "free" }))
            assert.is_nil(move)
        end)

        it("still tops up the backpack's stacks in bag order", function()
            local slots = {
                slot(0, 1, stack(7, 5)), slot(1, 1, stack(7, 3)), slot(2, 1, stack(7, 5)), slot(2, 2),
            }
            assert.equal("1:1>0:1 merge", (planned(ns, slots, 1)))
            slots[3].facts = nil
            assert.equal("1:1>0:1 merge", (planned(ns, slots, 1)))
        end)

        it("comes after a specialty bag, as the other ordinary bags do", function()
            local slots = {
                slot(0, 1), slot(1, 1, facts(7, { itemFamily = 4 })), slot(2, 1), slot(3, 1, nil, SOUL),
            }
            assert.equal("1:1>3:1 free", (planned(ns, slots, 1)))
        end)
    end)

    it("returns every field of the move", function()
        local slots = { slot(0, 3, stack(7, 18)), slot(1, 2, stack(7, 5)) }
        assert.same({ { kind = "merge", fromBag = 1, fromSlot = 2, toBag = 0, toSlot = 3, itemID = 7,
            count = 5, toCount = 18, moved = 2 } }, (ns.Empty.NextMoves(slots, 1, nil, true)))
        slots[1].facts = nil
        assert.same({ { kind = "free", fromBag = 1, fromSlot = 2, toBag = 0, toSlot = 3, itemID = 7,
            count = 5, toCount = 0, moved = 5 } }, (ns.Empty.NextMoves(slots, 1, nil, true)))
    end)

    it("moves the rest of a stack on, to the next partial stack or a free slot", function()
        local slots = { slot(0, 1, stack(7, 20)), slot(0, 2), slot(1, 1, stack(7, 3)), slot(1, 2, stack(8, 1)) }
        assert.equal("1:1>0:2 free", (planned(ns, slots, 1)))
    end)

    it("with two partial stacks and one free slot fills the free slot, then tops it up", function()
        local slots = { slot(0, 1), slot(1, 1, stack(7, 12)), slot(1, 2, stack(7, 5)) }
        assert.equal("1:1>0:1 free", (planned(ns, slots, 1)))
        -- The next scan: the stack placed earlier is an ordinary partial stack.
        slots[1].facts, slots[2].facts = stack(7, 12), nil
        assert.equal("1:2>0:1 merge", (planned(ns, slots, 1)))
    end)

    it("goes to the next item when the first has no place", function()
        local slots = { slot(0, 1, stack(8, 1)), slot(1, 1, stack(7, 3)), slot(1, 2, stack(8, 4)) }
        assert.equal("1:2>0:1 merge", (planned(ns, slots, 1)))
    end)

    it("never plans into the clicked bag or the keyring", function()
        local slots = {
            slot(1, 1, stack(7, 5)), slot(1, 2, stack(7, 5)), slot(1, 3),
            slot(-2, 1, stack(7, 5), KEYRING), slot(-2, 2, nil, KEYRING),
        }
        local move, reason = planned(ns, slots, 1)
        assert.is_nil(move)
        assert.is_nil(reason)
    end)

    it("empties a specialty bag too", function()
        local slots = { slot(0, 1), slot(2, 1, facts(7, { itemFamily = 4 }), SOUL), slot(2, 2, nil, SOUL) }
        assert.equal("2:1>0:1 free", (planned(ns, slots, 2)))
    end)

    it("passes over a full specialty bag", function()
        local slots = {
            slot(0, 1), slot(1, 1, facts(7, { itemFamily = 4 })),
            slot(2, 1, facts(9, { itemFamily = 4 }), SOUL),
        }
        assert.equal("1:1>0:1 free", (planned(ns, slots, 1)))
    end)

    describe("refusals", function()
        local function world()
            return {
                slot(0, 1), slot(0, 2, stack(7, 5)), slot(2, 1), slot(2, 2, stack(7, 5)),
                slot(1, 1, stack(7, 3)),
            }
        end

        it("keeps a bag's free slots open after a refused top-up", function()
            assert.equal("1:1>2:2 merge", (planned(ns, world(), 1, refuse(ns, { 7, 0, "merge" }))))
            assert.equal("1:1>2:1 free",
                (planned(ns, world(), 1, refuse(ns, { 7, 0, "merge" }, { 7, 2, "merge" }))))
        end)

        it("keeps a bag's stacks open after a refused free slot", function()
            local slots = world()
            slots[2].facts = stack(7, 20)
            slots[4].facts = nil
            assert.equal("1:1>2:1 free", (planned(ns, slots, 1, refuse(ns, { 7, 0, "free" }))))
            assert.equal("1:1>0:2 merge",
                (planned(ns, world(), 1, refuse(ns, { 7, 0, "free" }))))
        end)

        it("does not affect other items or bags, and applies to specialty bags", function()
            assert.equal("1:1>0:2 merge",
                (planned(ns, world(), 1, refuse(ns, { 8, 0, "merge" }, { 7, 2, "merge" }))))
            local slots = { slot(0, 1), slot(1, 1, facts(7, { itemFamily = 4 })), slot(2, 1, nil, SOUL) }
            assert.equal("1:1>0:1 free", (planned(ns, slots, 1, refuse(ns, { 7, 2, "free" }))))
        end)

        it("leaves an item refused everywhere and moves the next", function()
            local slots = { slot(0, 1), slot(1, 1, facts(7)), slot(1, 2, facts(8)) }
            assert.equal("1:2>0:1 free", (planned(ns, slots, 1, refuse(ns, { 7, 0, "free" }))))
        end)
    end)

    describe("NOT_READY", function()
        local function world(f, family)
            return {
                slot(0, 1), slot(1, 1, facts(1)), slot(1, 2, f),
                slot(2, 1, nil, { specialty = family ~= nil, family = family }),
            }
        end

        it("asks for the item ID and the stack size", function()
            for _, key in ipairs({ "itemID", "maxStack" }) do
                local f = facts(7)
                f[key] = nil
                local move, reason = planned(ns, world(f), 1)
                assert.is_nil(move, key)
                assert.equal("NOT_READY", reason, key)
            end
        end)

        it("asks for the item family only when another carried bag needs it", function()
            assert.equal("NOT_READY", select(2, planned(ns, world(facts(7), 4), 1)))
            assert.equal("1:1>2:1 free", (planned(ns, world(facts(7)), 1)))
            -- A reagent bag decides by the reagent flag, the keyring is not a destination.
            local slots = world(facts(7))
            slots[#slots + 1] = slot(5, 1, nil, REAGENT)
            slots[#slots + 1] = slot(-2, 1, nil, KEYRING)
            assert.equal("1:1>2:1 free", (planned(ns, slots, 1)))
        end)

        it("does not count the clicked bag's own family", function()
            local slots = { slot(0, 1), slot(2, 1, facts(7), SOUL) }
            assert.equal("2:1>0:1 free", (planned(ns, slots, 2)))
        end)

        it("takes a missing family for none when the client cannot tell", function()
            assert.equal("1:1>0:1 free", (planned(ns, world(facts(7), 4), 1, nil, false)))
        end)

        it("ignores items in other bags", function()
            local slots = { slot(0, 1, { count = 1 }), slot(0, 2), slot(1, 1, facts(1)), slot(2, 1, nil, SOUL) }
            slots[3].facts.itemFamily = 0
            assert.equal("1:1>0:2 free", (planned(ns, slots, 1)))
        end)
    end)

    describe("LOCKED", function()
        it("when the source of the next move is locked", function()
            local slots = { slot(0, 1), slot(1, 1, facts(1, { locked = true })), slot(1, 2, facts(2)) }
            local move, reason = planned(ns, slots, 1)
            assert.is_nil(move)
            assert.equal("LOCKED", reason)
        end)

        it("when its destination is locked", function()
            local slots = { slot(0, 1, stack(7, 2, { locked = true })), slot(0, 2), slot(1, 1, stack(7, 3)) }
            assert.equal("LOCKED", select(2, planned(ns, slots, 1)))
        end)

        it("not for a locked item that has no place", function()
            local slots = { slot(0, 1, stack(8, 1)), slot(1, 1, facts(1, { locked = true })),
                slot(1, 2, stack(8, 4)) }
            assert.equal("1:2>0:1 merge", (planned(ns, slots, 1)))
        end)
    end)

    it("never errors on empty or malformed input", function()
        for _, slots in ipairs({ false, 7, "x", {}, { false, 1, "x", {} },
            { { bag = 1 }, { bag = 1, slot = 1, facts = 3 }, { bag = 0 } } }) do
            local moves, reason = ns.Empty.NextMoves(slots, 1, 5, true)
            assert.same({}, moves)
            assert.is_nil(reason)
        end
        assert.same({}, (ns.Empty.NextMoves(nil, nil, nil, nil)))
        local moves = ns.Empty.NextMoves({ slot(0, 1), slot(1, 1, facts(1)) }, nil, nil, true)
        assert.same({}, moves)
    end)
end)

describe("Empty.RefusedKey", function()
    it("differs per item, bag and kind", function()
        local key = newNS().Empty.RefusedKey
        assert.equal(key(1, 2, "merge"), key(1, 2, "merge"))
        assert.are_not.equal(key(1, 2, "merge"), key(1, 2, "free"))
        assert.are_not.equal(key(1, 2, "free"), key(1, 3, "free"))
        assert.are_not.equal(key(1, 2, "free"), key(2, 2, "free"))
        assert.are_not.equal(key(12, 3, "free"), key(1, 23, "free"))
        assert.is_string(key(nil, nil, nil))
    end)
end)

describe("Empty.Outcome", function()
    local ns

    before_each(function()
        ns = newNS()
    end)

    -- A move of `count` of item 7 from 1:1 onto `toCount` of it in 0:1, stacks of 20.
    local function move(count, toCount)
        return { kind = toCount > 0 and "merge" or "free", fromBag = 1, fromSlot = 1, toBag = 0,
            toSlot = 1, itemID = 7, count = count, toCount = toCount,
            moved = math.min(count, 20 - toCount) }
    end

    -- A count, {itemID, count}, or 0 for empty.
    local function content(v)
        if type(v) == "table" then
            return stack(v[1], v[2])
        end
        return v > 0 and stack(7, v) or nil
    end

    local function outcome(m, source, destination)
        return ns.Empty.Outcome({ slot(0, 1, content(destination)), slot(1, 1, content(source)) }, m)
    end

    it("done: both slots as expected", function()
        assert.equal("done", outcome(move(5, 0), 0, 5))
        assert.equal("done", outcome(move(5, 3), 0, 8))
        assert.equal("done", outcome(move(5, 18), 3, 20))
    end)

    it("unchanged: both as before", function()
        assert.equal("unchanged", outcome(move(5, 0), 5, 0))
        assert.equal("unchanged", outcome(move(5, 3), 5, 3))
    end)

    it("partial: one as expected, one as before", function()
        assert.equal("partial", outcome(move(5, 0), 0, 0))
        assert.equal("partial", outcome(move(5, 0), 5, 5))
        assert.equal("partial", outcome(move(5, 18), 3, 18))
        assert.equal("partial", outcome(move(5, 18), 5, 20))
    end)

    it("refused: the two stacks traded places", function()
        assert.equal("refused", outcome(move(5, 3), 3, 5))
    end)

    it("a trade of equal counts looks unchanged", function()
        assert.equal("unchanged", outcome(move(5, 5), 5, 5))
    end)

    it("a trade of a full stack looks done", function()
        assert.equal("done", outcome(move(20, 5), 5, 20))
    end)

    it("changed: loot in the vacated slot", function()
        assert.equal("changed", outcome(move(5, 0), { 9, 1 }, 5))
        assert.equal("changed", outcome(move(5, 3), 2, 8))
    end)

    it("changed: loot on the destination stack", function()
        assert.equal("changed", outcome(move(5, 3), 0, 10))
        assert.equal("changed", outcome(move(5, 3), 5, 4))
    end)

    it("changed: anything else", function()
        assert.equal("changed", outcome(move(5, 0), { 9, 5 }, 0))
        assert.equal("changed", outcome(move(5, 0), 0, { 9, 5 }))
        assert.equal("changed", outcome(move(5, 0), 2, 0))
        assert.equal("changed", outcome(move(5, 3), { 9, 3 }, 5))
    end)

    it("an outside change that leaves the expected contents cannot be told apart", function()
        -- Looted 2 of the item into the slot the top-up was leaving 3 in: it holds 3 after all.
        assert.equal("done", outcome(move(5, 18), { 7, 3 }, { 7, 20 }))
    end)

    it("never errors on empty or malformed input", function()
        assert.equal("changed", ns.Empty.Outcome(nil, move(5, 0)))
        assert.equal("changed", ns.Empty.Outcome({}, move(5, 0)))
        assert.equal("changed", ns.Empty.Outcome({ false, {} }, nil))
        assert.equal("changed", ns.Empty.Outcome({ slot(0, 1), slot(1, 1) }, {}))
    end)
end)

describe("Empty.NewJob", function()
    local ns

    before_each(function()
        ns = newNS()
    end)

    it("binds the planner to the clicked bag and allows 12 steps a slot", function()
        local job = ns.Empty.NewJob(2, true)
        assert.equal(2, job.bag)
        assert.equal(12, job.stepFactor)
        local slots = { slot(0, 1), slot(1, 1, facts(1)), slot(2, 1, facts(2)) }
        local moves, reason = job.NextMoves(slots, {})
        assert.is_nil(reason)
        assert.equal(2, moves[1].fromBag)
        assert.equal(ns.Empty.RefusedKey(2, 0, "free"), job.RefusedKey(moves[1]))
        local refused = { [job.RefusedKey(moves[1])] = true, [ns.Empty.RefusedKey(2, 1, "free")] = true }
        assert.same({}, (job.NextMoves(slots, refused)))
        assert.equal("unchanged", job.Outcome(slots, moves[1]))
        assert.is_string(job.RefusedKey(nil))
    end)

    it("passes knowsFamily on to the planner", function()
        local slots = { slot(0, 1), slot(1, 1, facts(1)), slot(2, 1, nil, SOUL) }
        assert.equal("NOT_READY", select(2, ns.Empty.NewJob(1, true).NextMoves(slots)))
        assert.equal(1, #ns.Empty.NewJob(1, false).NextMoves(slots))
    end)
end)

-- Whole runs ------------------------------------------------------------------------------------
-- A simulated game and a stand-in for Sorter.lua drive the real run of Logic/Sort.lua. The game
-- decides what a pickup pair does from its own item and bag kinds; it uses nothing of ns.Empty.

local KIND_BIT = { soul = 4, herb = 32, ench = 64 }
local BAG_ORDER = { 0, 1, 2, 3, 4, 5, -2 }
local KEYRING_ID = -2

-- A small fixed generator, so that the runs are the same every time and math.random's state is
-- left alone. random(n) is in 1..n.
local function generator(seed)
    local state = seed
    return function(n)
        state = (state * 16807) % 2147483647
        return state % n + 1
    end
end

local function key(bag, index)
    return bag .. ":" .. index
end

-- world = { items = { [id] = { max, kinds, reagent } },
--           bags = { [bag] = { size, kind (nil = ordinary), slots = { [i] = { id, count } } } },
--           mode = function(itemID, bag, kind) -> nil | "atonce" | "silent" | "trade" }
local function accepts(world, bag, itemID)
    local kind, item = world.bags[bag].kind, world.items[itemID]
    if kind == nil then
        return true
    end
    if kind == "reagent" then
        return item.reagent == true
    end
    return item.kinds[kind] == true
end

local function records(world)
    local out = {}
    for _, bag in ipairs(BAG_ORDER) do
        local b = world.bags[bag]
        for i = 1, b and b.size or 0 do
            local k = key(bag, i)
            local held = b.slots[i]
            if world.stale[k] ~= nil then
                held = world.stale[k] or nil
            end
            local f
            if held then
                local item = world.items[held.id]
                local family = 0
                for kind in pairs(item.kinds) do
                    family = family + KIND_BIT[kind]
                end
                f = facts(held.id, { count = held.count, maxStack = item.max, itemFamily = family,
                    isReagent = item.reagent, locked = world.locked[k] })
            end
            out[#out + 1] = slot(bag, i, f, {
                specialty = b.kind ~= nil,
                family = bag == KEYRING_ID and 256 or KIND_BIT[b.kind] or 0,
                reagentBag = b.kind == "reagent",
                keyring = bag == KEYRING_ID,
            })
        end
    end
    return out
end

local function totals(world)
    local out = {}
    local function add(held)
        if held then
            out[held.id] = (out[held.id] or 0) + held.count
        end
    end
    for _, b in pairs(world.bags) do
        for i = 1, b.size do
            add(b.slots[i])
        end
    end
    add(world.cursor)
    return out
end

-- The pickup pair. Returns what the game did: "moved", "atonce" (the item stays on the cursor),
-- "silent" or "trade". `refused` collects the places that said no.
local function pickupPair(world, move, refused, seen)
    local from, to = world.bags[move.fromBag].slots, world.bags[move.toBag].slots
    local a, b = from[move.fromSlot], to[move.toSlot]
    assert(a, "picked up an empty slot")
    assert(accepts(world, move.toBag, a.id), "planned into a bag that does not take the item")
    assert(not b or (b.id == a.id and b.count < world.items[a.id].max), "dropped onto a wrong slot")
    local kind = b and "merge" or "free"
    local place = a.id .. "/" .. move.toBag .. "/" .. kind
    assert(not refused[place], "tried a refused place again: " .. place)
    local mode = world.mode(a.id, move.toBag, kind)
    if mode == "atonce" then
        refused[place] = true
        world.cursor, world.cursorSlot, from[move.fromSlot] = a, move.fromSlot, nil
    elseif mode == "silent" then
        refused[place] = true
    elseif mode == "trade" then
        -- A full stack that trades places cannot be told from a top-up (research R5): it may
        -- be tried once more.
        if a.count < world.items[a.id].max then
            refused[place] = true
        else
            seen.fullTrade = seen.fullTrade + 1
        end
        from[move.fromSlot], to[move.toSlot] = b, a
    elseif b then
        local n = math.min(a.count, world.items[a.id].max - b.count)
        to[move.toSlot] = { id = a.id, count = b.count + n }
        from[move.fromSlot] = a.count > n and { id = a.id, count = a.count - n } or nil
    else
        to[move.toSlot], from[move.fromSlot] = a, nil
    end
    mode = mode or "moved"
    seen[mode] = (seen[mode] or 0) + 1
    return mode
end

-- Runs one emptying to its end. Events arrive in random order; the watchdog fires only when no
-- event is left, and a run with neither would hang.
local function drive(ns, world, clicked, random, seen)
    local run = ns.Sort.NewRun()
    local env = { canMove = true, inCombat = false, cursorBusy = false, windowShown = true,
        spellWaiting = false }
    local events, refused = {}, {}
    local armed, last
    local steps = 0
    world.stale, world.locked = {}, {}

    local function lock(bag, index)
        world.locked[key(bag, index)] = true
    end

    local handle

    local function unlockEvent(bag, index)
        events[#events + 1] = function()
            world.locked[key(bag, index)] = nil
            handle(run:OnLock(records(world), env, bag, index, false))
        end
    end

    local function flushEvent(before)
        events[#events + 1] = function()
            if before then
                before()
            end
            handle(run:OnSettled(records(world), env))
        end
    end

    -- Now and then a slot outside the move is still settling.
    local function strayLock()
        local bag = BAG_ORDER[random(6)]
        local b = world.bags[bag]
        if not b then
            return
        end
        local index = random(b.size)
        if b.slots[index] and not world.locked[key(bag, index)] then
            seen.stray = seen.stray + 1
            lock(bag, index)
            unlockEvent(bag, index)
        end
    end

    local function perform(move)
        steps = steps + 1
        assert(move.fromBag == clicked, "moved from another bag")
        assert(move.toBag ~= clicked and move.toBag ~= KEYRING_ID, "moved into a forbidden bag")
        local k1, k2 = key(move.fromBag, move.fromSlot), key(move.toBag, move.toSlot)
        assert(not world.locked[k1] and not world.locked[k2], "picked up a locked slot")
        local old = { [k1] = world.bags[move.fromBag].slots[move.fromSlot] or false,
            [k2] = world.bags[move.toBag].slots[move.toSlot] or false }
        local result = pickupPair(world, move, refused, seen)
        if result == "atonce" then
            -- The driver's ClearCursor; the slot may stay locked for a moment.
            world.bags[move.fromBag].slots[world.cursorSlot], world.cursor = world.cursor, nil
            if random(3) == 1 then
                seen.lockedRefusal = seen.lockedRefusal + 1
                lock(move.fromBag, move.fromSlot)
                unlockEvent(move.fromBag, move.fromSlot)
            end
            return run:OnRefused(records(world), env, move)
        end
        lock(move.fromBag, move.fromSlot)
        lock(move.toBag, move.toSlot)
        unlockEvent(move.fromBag, move.fromSlot)
        unlockEvent(move.toBag, move.toSlot)
        if result == "moved" and random(5) == 1 then
            -- One record is re-read later than the other.
            local late = random(2) == 1 and k1 or k2
            world.stale[late] = old[late]
            seen.stale = seen.stale + 1
            flushEvent()
            flushEvent(function()
                world.stale[late] = nil
            end)
        elseif result ~= "silent" or random(2) == 1 then
            flushEvent()
        end
        if random(8) == 1 then
            strayLock()
        end
        return nil
    end

    handle = function(action)
        while action do
            local nextAction
            if action.type == "move" then
                assert.equal(1, #action.moves)
                nextAction = perform(action.moves[1])
                if not nextAction then
                    armed = run.token
                end
            elseif action.type == "wait" then
                if action.locked then
                    armed = run.token
                end
            else
                last = action
            end
            action = nextAction
        end
    end

    -- Locks left over from before the click.
    for _ = 1, random(4) - 1 do
        strayLock()
    end
    handle(run:Start(records(world), env, ns.Empty.NewJob(clicked, true)))
    local turns = 0
    while run:IsActive() do
        turns = turns + 1
        assert(turns < 20000, "the run does not end")
        if #events > 0 then
            table.remove(events, random(#events))()
        else
            assert(armed == run.token, "the run waits for nothing")
            seen.watchdog = seen.watchdog + 1
            handle(run:OnTimeout(records(world), env))
        end
    end
    return last, refused, steps
end

-- The checks every finished run must pass.
local function check(world, clicked, before, last, refused)
    assert.same({ type = "done" }, last)
    assert.same(before, totals(world))
    assert.is_nil(world.cursor)
    for i, held in pairs(world.bags[clicked].slots) do
        for bag, b in pairs(world.bags) do
            if bag ~= clicked and bag ~= KEYRING_ID and accepts(world, bag, held.id) then
                for j = 1, b.size do
                    local there = b.slots[j]
                    local kind = there and "merge" or "free"
                    if not there or (there.id == held.id and there.count < world.items[held.id].max) then
                        assert(refused[held.id .. "/" .. bag .. "/" .. kind],
                            "slot " .. i .. " still had a place in bag " .. bag)
                    end
                end
            end
        end
    end
end

local function randomWorld(random)
    local world = { items = {}, bags = {} }
    local kinds = { "soul", "herb", "ench" }
    for id = 1, 7 do
        local item = { max = ({ 1, 1, 5, 20, 20 })[random(5)], kinds = {}, reagent = random(3) == 1 }
        if random(3) == 1 then
            item.kinds[kinds[random(3)]] = true
        end
        world.items[id] = item
    end
    local clicked = random(5)
    for _, bag in ipairs(BAG_ORDER) do
        -- Some bag slots are empty; the backpack, the clicked bag and the keyring are there.
        if bag == 0 or bag == clicked or bag == KEYRING_ID or random(5) > 1 then
            local b = { size = 2 + random(7), slots = {} }
            if bag == 5 then
                b.kind = "reagent"
            elseif bag > 0 and random(3) == 1 then
                b.kind = kinds[random(3)]
            elseif bag == KEYRING_ID then
                b.kind = "reagent"
            end
            world.bags[bag] = b
            local fill = random(5) - 1
            for i = 1, b.size do
                if random(4) <= fill then
                    local id = random(7)
                    -- A specialty bag only holds what it takes.
                    if bag == KEYRING_ID or accepts(world, bag, id) then
                        local max = world.items[id].max
                        b.slots[i] = { id = id, count = random(2) == 1 and max or random(max) }
                    end
                end
            end
        end
    end
    local modes = {}
    local refusing = random(4) - 1 -- 0: nothing is refused; 3: most places are
    world.mode = function(id, bag, kind)
        local place = id .. "/" .. bag .. "/" .. kind
        if modes[place] == nil then
            modes[place] = false
            if random(4) <= refusing then
                local choices = kind == "merge" and { "atonce", "silent", "trade", "trade" }
                    or { "atonce", "silent" }
                modes[place] = choices[random(#choices)]
            end
        end
        return modes[place] or nil
    end
    return world, clicked
end

local function counters()
    return setmetatable({ fullTrade = 0, stale = 0, stray = 0, lockedRefusal = 0, watchdog = 0 },
        { __index = function() return 0 end })
end

describe("Whole emptying runs", function()
    local ns

    before_each(function()
        ns = newNS()
    end)

    it("end, keep every item and leave nothing that still has a place", function()
        local random = generator(20261224)
        local seen = counters()
        local emptied, leftOver = 0, 0
        for _ = 1, 1000 do
            local world, clicked = randomWorld(random)
            local before = totals(world)
            local last, refused = drive(ns, world, clicked, random, seen)
            check(world, clicked, before, last, refused)
            if next(world.bags[clicked].slots) then
                leftOver = leftOver + 1
            else
                emptied = emptied + 1
            end
        end
        -- The runs did meet what they are here for.
        assert.is_true(emptied > 0 and leftOver > 0)
        for _, name in ipairs({ "moved", "atonce", "silent", "trade", "fullTrade", "stale", "stray",
            "lockedRefusal", "watchdog" }) do
            assert.is_true(seen[name] > 0, name)
        end
    end)

    it("end without STUCK when every bag refuses every top-up and free slot (R4)", function()
        local random = generator(36)
        local world = { items = {}, bags = {} }
        local clicked = 1
        for id = 1, 36 do
            world.items[id] = { max = 20, kinds = {}, reagent = true }
        end
        for _, bag in ipairs({ 0, 1, 2, 3, 4, 5 }) do
            local b = { size = bag == clicked and 36 or 37, slots = {} }
            if bag == 5 then
                b.kind = "reagent"
            end
            for id = 1, 36 do
                b.slots[id] = { id = id, count = bag == clicked and 5 or 3 }
            end
            world.bags[bag] = b
        end
        world.mode = function(id, bag, kind)
            if kind == "free" then
                return (id + bag) % 2 == 0 and "atonce" or "silent"
            end
            return ({ "atonce", "silent", "trade" })[(id + bag) % 3 + 1]
        end
        local before = totals(world)
        local last, refused, steps = drive(ns, world, clicked, random, counters())
        check(world, clicked, before, last, refused)
        assert.equal(360, steps) -- 36 items, two kinds of refusal in each of 5 bags
    end)
end)
