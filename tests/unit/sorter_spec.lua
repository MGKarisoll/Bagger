-- Spec for Sorter.lua (003, contracts/sort.md § ns.Sorter): the driver of a sort run, loaded with
-- the real Logic/Sort.lua and stubs for everything that touches the client.
local load = require("tests.helpers.load").load

local GLOBALS = { "InCombatLockdown", "C_Timer", "BaggerFrame", "CreateFrame" }

describe("Sorter", function()
    local ns, Sorter, slots, run
    local pickups, said, timers, held, drops
    local updates, clears, orderedCalls, cursorCalls
    local combat, shown, cursorOverride, refuse, lockEvents
    local saved = {}

    local function find(bag, index)
        for _, s in ipairs(slots) do
            if s.bag == bag and s.slot == index then
                return s
            end
        end
        return nil
    end

    local function item(bag, index, category, itemID, o)
        o = o or {}
        return {
            bag = bag, slot = index, category = category,
            specialty = o.specialty and true or false, family = o.family or 0, keyring = false,
            facts = {
                itemID = itemID, count = o.count or 1, quality = 1, classID = 15, subclassID = 0,
                maxStack = o.maxStack or 1, itemFamily = o.itemFamily, locked = false,
            },
        }
    end

    local function empty(bag, index, o)
        o = o or {}
        return { bag = bag, slot = index, specialty = o.specialty and true or false,
            family = o.family or 0, keyring = false }
    end

    -- The game's side of a pickup pair: the first call puts the slot's item on the cursor and
    -- locks the slot, the second drops it (an exchange, or a merge onto the same item).
    local function gamePickup(bag, index)
        pickups[#pickups + 1] = bag .. ":" .. index
        local rec = find(bag, index)
        if held == nil then
            held = rec
            rec.facts.locked = true
            if lockEvents then
                Sorter.OnLockChanged(bag, index)
            end
            return
        end
        drops = drops + 1
        if refuse == true or (type(refuse) == "table" and refuse[drops]) then
            return -- the drop is refused: the item stays on the cursor
        end
        local from, to = held, rec
        held = nil
        local f, t = from.facts, to.facts
        if t and f.itemID == t.itemID and t.count < t.maxStack then
            local n = math.min(f.count, t.maxStack - t.count)
            t.count, f.count = t.count + n, f.count - n
            if f.count == 0 then
                from.facts, from.category = nil, nil
            end
        else
            from.facts, to.facts = t, f
            from.category, to.category = to.category, from.category
        end
        for _, s in ipairs({ from, to }) do
            if s.facts then
                s.facts.locked = true
            end
        end
        if lockEvents then
            Sorter.OnLockChanged(bag, index)
        end
    end

    -- The server's answer: the slots unlock and the bags are rescanned.
    local function settle()
        for _, s in ipairs(slots) do
            if s.facts then
                s.facts.locked = false
            end
        end
        Sorter.OnBagsSettled()
    end

    local function arrangement()
        local out = {}
        for i, s in ipairs(slots) do
            out[i] = s.facts and s.facts.itemID or 0
        end
        return out
    end

    before_each(function()
        for _, g in ipairs(GLOBALS) do
            saved[g] = _G[g]
        end
        pickups, said, timers, held, drops = {}, {}, {}, nil, 0
        updates, clears, orderedCalls, cursorCalls = 0, 0, 0, 0
        combat, shown, cursorOverride, refuse, lockEvents = false, true, nil, false, false
        slots = {
            item(0, 1, "JUNK", 30), item(0, 2, "QUEST", 10), item(0, 3, "MISC", 40),
            item(1, 1, "EQUIPMENT", 20), empty(1, 2),
        }

        ns = {}
        load("Logic/Categories.lua", ns)
        load("Logic/Layout.lua", ns)
        load("Logic/Sort.lua", ns)
        local newRun = ns.Sort.NewRun
        ns.Sort.NewRun = function()
            run = newRun()
            return run
        end
        ns.Compat = {
            PickupItem = gamePickup,
            CursorBusy = function()
                cursorCalls = cursorCalls + 1
                if cursorOverride ~= nil then
                    return cursorOverride
                end
                return held ~= nil
            end,
            ClearCursor = function()
                clears = clears + 1
                if held then
                    held.facts.locked = false
                    held = nil
                end
            end,
        }
        ns.Inventory = {
            OrderedSlots = function(self)
                assert.equal(ns.Inventory, self) -- colon call
                orderedCalls = orderedCalls + 1
                return slots
            end,
        }
        ns.Core = { Say = function(msg) said[#said + 1] = msg end }
        ns.L = setmetatable({}, { __index = function(_, key) return "L:" .. key end })
        ns.UI = { UpdateSortButton = function() updates = updates + 1 end }
        _G.InCombatLockdown = function() return combat end
        _G.C_Timer = { After = function(seconds, fn) timers[#timers + 1] = { seconds = seconds, fn = fn } end }
        _G.BaggerFrame = { IsShown = function() return shown end }
        run = nil
        Sorter = load("Sorter.lua", ns).Sorter
    end)

    after_each(function()
        for _, g in ipairs(GLOBALS) do
            _G[g] = saved[g]
        end
    end)

    describe("Start", function()
        it("performs a move as a pickup of the from slot, then the to slot, and nothing else", function()
            Sorter.Start()
            -- Slot 0:1 holds JUNK and wants the QUEST item of 0:2.
            assert.same({ "0:2", "0:1" }, pickups)
            assert.equal(0, clears)
            assert.same({}, said)
            assert.is_true(Sorter.IsActive())
        end)

        it("issues the next move only after the bags have settled, until done", function()
            Sorter.Start()
            assert.equal(2, #pickups)
            for _ = 1, 10 do
                if not Sorter.IsActive() then break end
                local before = #pickups
                settle()
                assert.is_true(#pickups == before or #pickups == before + 2)
            end
            assert.is_false(Sorter.IsActive())
            assert.same({ 10, 20, 40, 30, 0 }, arrangement())
            assert.same({}, said) -- "done" prints nothing
            assert.equal(0, clears)
            assert.equal(0, #pickups % 2)
        end)

        it("performs every move of a batch in order", function()
            ns.Sort.BATCH = 4
            slots = { item(0, 1, "EQUIPMENT", 20), item(0, 2, "QUEST", 10), item(0, 3, "CRAFTING", 50),
                item(0, 4, "JUNK", 30), item(0, 5, "MISC", 40) }
            Sorter.Start()
            assert.same({ "0:2", "0:1", "0:5", "0:4" }, pickups)
        end)

        it("while a run is active cancels it and prints nothing", function()
            Sorter.Start()
            Sorter.Start()
            assert.is_false(Sorter.IsActive())
            assert.same({}, said)
            assert.equal(2, #pickups) -- the cancelling click moved nothing
            settle()
            assert.equal(2, #pickups) -- and the run does not go on
        end)

        it("after a cancel starts a new run", function()
            Sorter.Start()
            Sorter.Start()
            settle()
            Sorter.Start()
            assert.is_true(Sorter.IsActive())
            assert.equal(4, #pickups)
        end)

        it("with nothing to move stays idle and prints nothing", function()
            slots = { item(0, 1, "QUEST", 10), item(0, 2, "JUNK", 30), empty(0, 3) }
            Sorter.Start()
            assert.is_false(Sorter.IsActive())
            assert.same({}, pickups)
            assert.same({}, said)
        end)

        it("issues no pickup and reports UNAVAILABLE when PickupItem is nil", function()
            ns.Compat.PickupItem = nil
            Sorter.Start()
            assert.same({}, pickups)
            assert.same({ "L:SORT_STOP_UNAVAILABLE" }, said)
            assert.is_false(Sorter.IsActive())
        end)

        it("does not start in combat, with a busy cursor or with the window hidden", function()
            combat = true
            Sorter.Start()
            combat, cursorOverride = false, true
            Sorter.Start()
            cursorOverride, shown = nil, false
            Sorter.Start()
            assert.same({ "L:SORT_STOP_COMBAT", "L:SORT_STOP_CURSOR", "L:SORT_STOP_WINDOW" }, said)
            assert.same({}, pickups)
            assert.equal(0, clears) -- a cursor the player filled is never cleared
            assert.is_false(Sorter.IsActive())
        end)

        it("treats a missing BaggerFrame as a hidden window", function()
            _G.BaggerFrame = nil
            Sorter.Start()
            assert.same({ "L:SORT_STOP_WINDOW" }, said)
        end)
    end)

    describe("Stop", function()
        it("ends the active run and prints the reason's message exactly once", function()
            Sorter.Start()
            Sorter.Stop("WINDOW")
            assert.is_false(Sorter.IsActive())
            assert.same({ "L:SORT_STOP_WINDOW" }, said)
            Sorter.Stop("WINDOW")
            assert.same({ "L:SORT_STOP_WINDOW" }, said)
        end)

        it("prints nothing for CANCELLED", function()
            Sorter.Start()
            Sorter.Stop("CANCELLED")
            assert.is_false(Sorter.IsActive())
            assert.same({}, said)
        end)

        it("prints each other reason's own text", function()
            for _, reason in ipairs({ "COMBAT", "COMBAT_STARTED", "CURSOR", "PLAYER", "CHANGED", "WINDOW",
                "INTERACTION", "NOT_READY", "TIMEOUT", "STUCK", "UNAVAILABLE" }) do
                said = {}
                slots = { item(0, 1, "JUNK", 30), item(0, 2, "QUEST", 10) }
                Sorter.Start()
                assert.is_true(Sorter.IsActive())
                Sorter.Stop(reason)
                assert.same({ "L:SORT_STOP_" .. reason }, said)
            end
        end)

        it("does nothing when idle, also before any run existed", function()
            Sorter.Stop("WINDOW")
            assert.same({}, said)
            assert.equal(0, updates)
            assert.equal(0, orderedCalls)
            assert.is_nil(run)
        end)

        it("a stopped run never goes on", function()
            Sorter.Start()
            Sorter.Stop("INTERACTION")
            settle()
            Sorter.OnLockChanged(0, 1)
            assert.equal(2, #pickups)
            assert.is_false(Sorter.IsActive())
        end)
    end)

    describe("IsActive", function()
        it("is false before any run, true while waiting, false after the end", function()
            assert.is_false(Sorter.IsActive())
            Sorter.Start()
            assert.is_true(Sorter.IsActive())
            Sorter.Stop("WINDOW")
            assert.is_false(Sorter.IsActive())
        end)
    end)

    describe("while no run is active", function()
        local function assertNothingBuilt()
            assert.equal(0, orderedCalls)
            assert.equal(0, cursorCalls)
            assert.equal(0, updates)
            assert.same({}, pickups)
            assert.same({}, said)
        end

        it("OnBagsSettled and OnLockChanged return at once, before any run existed", function()
            _G.InCombatLockdown = function() error("env must not be built") end
            Sorter.OnBagsSettled()
            Sorter.OnLockChanged(0, 1)
            Sorter.OnLockChanged(16, nil)
            assertNothingBuilt()
        end)

        it("and after a run has ended", function()
            Sorter.Start()
            Sorter.Stop("CANCELLED")
            orderedCalls, cursorCalls, updates, pickups = 0, 0, 0, {}
            _G.InCombatLockdown = function() error("env must not be built") end
            Sorter.OnBagsSettled()
            Sorter.OnLockChanged(0, 1)
            assertNothingBuilt()
        end)
    end)

    describe("OnLockChanged", function()
        local seen

        before_each(function()
            Sorter.Start()
            seen = {}
            run.OnLock = function(_, _, _, bag, slot, locked)
                seen[#seen + 1] = { bag = bag, slot = slot, locked = locked }
                return { type = "wait" }
            end
        end)

        it("passes the record's facts.locked", function()
            find(0, 3).facts.locked = true
            Sorter.OnLockChanged(0, 3)
            find(0, 3).facts.locked = false
            Sorter.OnLockChanged(0, 3)
            assert.same({ { bag = 0, slot = 3, locked = true }, { bag = 0, slot = 3, locked = false } }, seen)
        end)

        it("passes false for an empty slot and for a slot it does not know", function()
            Sorter.OnLockChanged(1, 2)
            Sorter.OnLockChanged(3, 9)
            assert.same({ { bag = 1, slot = 2, locked = false }, { bag = 3, slot = 9, locked = false } }, seen)
        end)

        it("accepts a nil slot (equipped gear)", function()
            assert.has_no.errors(function() Sorter.OnLockChanged(16, nil) end)
            assert.same({ { bag = 16, locked = false } }, seen)
        end)
    end)

    it("does not take the lock events of its own pickups for a busy cursor or a player action", function()
        -- The game raises ITEM_LOCK_CHANGED inside the pickup call, while the item is on the cursor.
        lockEvents = true
        Sorter.Start()
        assert.is_true(Sorter.IsActive())
        assert.same({}, said)
        lockEvents = false
        for _ = 1, 10 do
            if not Sorter.IsActive() then break end
            lockEvents = true
            settle()
            lockEvents = false
        end
        assert.same({ 10, 20, 40, 30, 0 }, arrangement())
        assert.same({}, said)
    end)

    describe("env", function()
        it("is read fresh on every call into the run", function()
            local envs = {}
            Sorter.Start()
            run.OnSettled = function(_, _, env)
                envs[#envs + 1] = env
                return { type = "wait" }
            end
            run.OnLock = function(_, _, env)
                envs[#envs + 1] = env
                return { type = "wait" }
            end
            Sorter.OnBagsSettled()
            combat = true
            Sorter.OnBagsSettled()
            combat, shown = false, false
            Sorter.OnLockChanged(0, 1)
            shown, cursorOverride = true, true
            Sorter.OnBagsSettled()
            cursorOverride = nil
            ns.Compat.PickupItem = nil
            Sorter.OnLockChanged(0, 1)
            assert.same({
                { inCombat = false, cursorBusy = false, canMove = true, windowShown = true },
                { inCombat = true, cursorBusy = false, canMove = true, windowShown = true },
                { inCombat = false, cursorBusy = false, canMove = true, windowShown = false },
                { inCombat = false, cursorBusy = true, canMove = true, windowShown = true },
                { inCombat = false, cursorBusy = false, canMove = false, windowShown = true },
            }, envs)
        end)

        it("takes the slots from ns.Inventory:OrderedSlots() on every call", function()
            Sorter.Start()
            local n = orderedCalls
            assert.is_true(n >= 1)
            Sorter.OnBagsSettled()
            assert.is_true(orderedCalls > n)
        end)
    end)

    describe("ns.UI.UpdateSortButton", function()
        it("is called after every state change", function()
            Sorter.Start()
            assert.equal(1, updates)
            Sorter.Start() -- cancel
            assert.equal(2, updates)
            Sorter.Start()
            assert.equal(3, updates)
            Sorter.Stop("WINDOW")
            assert.equal(4, updates)
            combat = true
            Sorter.Start() -- refused
            assert.equal(5, updates)
        end)

        it("is called when a run ends by itself", function()
            Sorter.Start()
            local last
            for _ = 1, 10 do
                if not Sorter.IsActive() then break end
                last = updates
                settle()
            end
            assert.is_true(updates > last)
        end)

        it("may be absent", function()
            ns.UI = nil
            assert.has_no.errors(function()
                Sorter.Start()
                Sorter.Start()
            end)
            ns.UI = {}
            assert.has_no.errors(function()
                Sorter.Start()
                Sorter.Stop("WINDOW")
            end)
        end)
    end)

    -- T021: a drop the game refuses (research R13) and the watchdog (research R2).
    describe("refused drop", function()
        it("clears the cursor once, issues nothing more and stops with STUCK for an ordinary move", function()
            refuse = true
            Sorter.Start()
            assert.same({ "0:2", "0:1" }, pickups)
            assert.equal(1, clears)
            assert.is_nil(held) -- nothing is left on the cursor
            assert.same({ "L:SORT_STOP_STUCK" }, said)
            assert.is_false(Sorter.IsActive())
            assert.same({ 30, 10, 40, 20, 0 }, arrangement()) -- the item is back in its slot
        end)

        it("issues no further move of the batch", function()
            ns.Sort.BATCH = 4
            slots = { item(0, 1, "EQUIPMENT", 20), item(0, 2, "QUEST", 10), item(0, 3, "CRAFTING", 50),
                item(0, 4, "JUNK", 30), item(0, 5, "MISC", 40) }
            refuse = { [1] = true }
            Sorter.Start()
            assert.same({ "0:2", "0:1" }, pickups)
            assert.equal(1, clears)
            assert.same({ "L:SORT_STOP_STUCK" }, said)
        end)

        it("performs the action of run:OnRefused, with the refused move, fresh slots and env", function()
            Sorter.Start()
            Sorter.Stop("CANCELLED")
            slots = { item(0, 1, "JUNK", 30), item(0, 2, "QUEST", 10), item(0, 3, "JUNK", 31),
                item(0, 4, "QUEST", 11) }
            local got
            run.OnRefused = function(_, givenSlots, env, move)
                got = { slots = givenSlots, env = env, move = move }
                refuse = false
                -- Carry on without that item (what the run does for a move into a specialty bag).
                return { type = "move", moves = { { kind = "place", fromBag = 0, fromSlot = 4,
                    toBag = 0, toSlot = 3 } } }
            end
            pickups, timers, refuse = {}, {}, true
            Sorter.Start()
            assert.equal(1, clears)
            assert.equal(slots, got.slots)
            assert.same({ inCombat = false, cursorBusy = false, canMove = true, windowShown = true }, got.env)
            assert.same({ kind = "place", fromBag = 0, fromSlot = 2, toBag = 0, toSlot = 1 }, got.move)
            assert.same({ "0:2", "0:1", "0:4", "0:3" }, pickups)
            assert.same({}, said)
            assert.is_true(Sorter.IsActive())
            assert.equal(1, #timers) -- one watchdog, for the move that went out
        end)

        it("never clears the cursor when it is empty after the pair", function()
            Sorter.Start()
            for _ = 1, 10 do
                if not Sorter.IsActive() then break end
                settle()
            end
            assert.equal(0, clears)
        end)

        it("never clears a cursor that was busy before Start", function()
            cursorOverride = true
            Sorter.Start()
            assert.equal(0, clears)
            assert.same({ "L:SORT_STOP_CURSOR" }, said)
        end)
    end)

    describe("watchdog", function()
        it("is armed once after a move, for 3 seconds", function()
            Sorter.Start()
            assert.equal(1, #timers)
            assert.equal(3, timers[1].seconds)
            settle()
            assert.equal(2, #timers)
        end)

        it("is not armed when nothing was issued", function()
            combat = true
            Sorter.Start()
            combat = false
            slots = { item(0, 1, "QUEST", 10) }
            Sorter.Start()
            assert.equal(0, #timers)
        end)

        it("is not armed again by a plain wait", function()
            Sorter.Start()
            Sorter.OnBagsSettled() -- the slots are still locked: wait
            assert.is_true(Sorter.IsActive())
            assert.equal(1, #timers)
        end)

        it("is armed after a wait that follows LOCKED", function()
            find(0, 1).facts.locked = true
            Sorter.Start()
            assert.same({}, pickups)
            assert.is_true(Sorter.IsActive())
            assert.equal(1, #timers)
            assert.equal(3, timers[1].seconds)
            timers[1].fn()
            assert.same({ "L:SORT_STOP_TIMEOUT" }, said)
            assert.is_false(Sorter.IsActive())
        end)

        it("a callback with the current token stops with TIMEOUT, once", function()
            Sorter.Start()
            timers[1].fn()
            assert.same({ "L:SORT_STOP_TIMEOUT" }, said)
            assert.is_false(Sorter.IsActive())
            timers[1].fn()
            assert.same({ "L:SORT_STOP_TIMEOUT" }, said)
        end)

        it("a callback with a stale token does nothing", function()
            Sorter.Start()
            settle() -- the next move went out: the first watchdog is stale
            assert.equal(2, #timers)
            timers[1].fn()
            assert.same({}, said)
            assert.is_true(Sorter.IsActive())
            timers[2].fn()
            assert.same({ "L:SORT_STOP_TIMEOUT" }, said)
        end)

        it("does nothing after the run ended or was cancelled", function()
            Sorter.Start()
            Sorter.Start() -- cancel
            timers[1].fn()
            assert.same({}, said)
            Sorter.Start()
            for _ = 1, 10 do
                if not Sorter.IsActive() then break end
                settle()
            end
            for _, timer in ipairs(timers) do
                timer.fn()
            end
            assert.same({}, said)
        end)

        it("is nil-safe without C_Timer", function()
            _G.C_Timer = nil
            assert.has_no.errors(function() Sorter.Start() end)
            assert.is_true(Sorter.IsActive())
        end)
    end)

    -- T022: the events that end a run (research R6).
    describe("stop events", function()
        local registered, onEvent, frames, rejected

        local INTERACTION = { "MERCHANT_SHOW", "MERCHANT_CLOSED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
            "MAIL_SHOW", "MAIL_CLOSED", "TRADE_SHOW", "TRADE_CLOSED" }

        before_each(function()
            registered, frames, rejected, onEvent = {}, 0, {}, nil
            _G.CreateFrame = function()
                frames = frames + 1
                local f = {}
                function f.RegisterEvent(_, event)
                    if rejected[event] then error("unknown event " .. event) end
                    registered[#registered + 1] = event
                end
                function f.SetScript(_, script, fn)
                    assert.equal("OnEvent", script) -- never OnUpdate
                    onEvent = fn
                end
                return f
            end
        end)

        it("registers PLAYER_REGEN_DISABLED and the eight interaction events on its own frame", function()
            Sorter.RegisterEvents()
            assert.equal(1, frames)
            local set = {}
            for _, event in ipairs(registered) do
                set[event] = true
            end
            assert.equal(9, #registered)
            assert.is_true(set.PLAYER_REGEN_DISABLED)
            for _, event in ipairs(INTERACTION) do
                assert.is_true(set[event], event)
            end
        end)

        it("registers only once", function()
            Sorter.RegisterEvents()
            Sorter.RegisterEvents()
            assert.equal(1, frames)
            assert.equal(9, #registered)
        end)

        it("skips an event name the frame rejects, without error", function()
            rejected = { MAIL_SHOW = true, TRADE_CLOSED = true, PLAYER_REGEN_DISABLED = true }
            assert.has_no.errors(function() Sorter.RegisterEvents() end)
            assert.equal(6, #registered)
            for _, event in ipairs(registered) do
                assert.is_nil(rejected[event])
            end
        end)

        it("PLAYER_REGEN_DISABLED stops the run with COMBAT_STARTED and its own message", function()
            Sorter.RegisterEvents()
            Sorter.Start()
            onEvent(nil, "PLAYER_REGEN_DISABLED")
            assert.is_false(Sorter.IsActive())
            assert.same({ "L:SORT_STOP_COMBAT_STARTED" }, said)
        end)

        for _, event in ipairs(INTERACTION) do
            it(event .. " stops the run with INTERACTION", function()
                Sorter.RegisterEvents()
                Sorter.Start()
                onEvent(nil, event)
                assert.is_false(Sorter.IsActive())
                assert.same({ "L:SORT_STOP_INTERACTION" }, said)
                settle()
                assert.equal(2, #pickups) -- it does not resume
            end)
        end

        it("events do nothing when idle", function()
            Sorter.RegisterEvents()
            onEvent(nil, "PLAYER_REGEN_DISABLED")
            for _, event in ipairs(INTERACTION) do
                onEvent(nil, event)
            end
            assert.same({}, said)
            assert.same({}, pickups)
            assert.equal(0, updates)
            assert.equal(0, orderedCalls)
        end)
    end)

    -- 008 (contracts/empty-bag.md § ns.Sorter): an emptying, the run with a job. Bag 1 is the one
    -- emptied; Logic/Empty.lua is the real planner and ns.Compat.SpellWaiting is a stub.
    describe("emptying", function()
        local waiting

        local function room()
            return { item(1, 1, "MISC", 10), item(1, 2, "MISC", 20), empty(0, 1), empty(2, 1), empty(2, 2) }
        end

        -- A pair the server does not carry out: nothing changes and nothing stays locked.
        local function ignoredPickup(bag, index)
            pickups[#pickups + 1] = bag .. ":" .. index
        end

        local function runToEnd()
            for _ = 1, 10 do
                if not Sorter.IsActive() then break end
                settle()
            end
        end

        before_each(function()
            load("Logic/Empty.lua", ns)
            waiting = false
            ns.Compat.SpellWaiting = function() return waiting end
            ns.Compat.HasItemFamily = true
            ns.L.EMPTY_LEFT = "L:EMPTY_LEFT %d"
            slots = room()
        end)

        describe("Empty", function()
            it("moves the bag's items out one move at a time and ends silently", function()
                Sorter.Empty(1)
                assert.same({ "1:1", "2:1" }, pickups)
                assert.is_true(Sorter.IsActive())
                settle()
                assert.same({ "1:1", "2:1", "1:2", "2:2" }, pickups)
                settle()
                assert.is_false(Sorter.IsActive())
                assert.same({ 0, 0, 0, 10, 20 }, arrangement())
                assert.same({}, said)
                assert.equal(0, clears)
            end)

            it("builds the job for the clicked bag, with HasItemFamily as a boolean", function()
                local newJob, got = ns.Empty.NewJob, {}
                ns.Empty.NewJob = function(bag, knowsFamily)
                    got[#got + 1] = { bag, knowsFamily }
                    return newJob(bag, knowsFamily)
                end
                Sorter.Empty(1)
                Sorter.Stop("CANCELLED")
                ns.Compat.HasItemFamily = nil
                slots = room()
                held = nil
                Sorter.Empty(1)
                assert.same({ { 1, true }, { 1, false } }, got)
            end)

            it("does nothing for a slot without a bag, and does not cancel a run for it", function()
                combat = true
                Sorter.Empty(3)
                assert.is_nil(run)
                assert.same({}, said)
                assert.equal(0, updates)
                combat = false
                Sorter.Empty(1)
                Sorter.Empty(3)
                assert.is_true(Sorter.IsEmptying())
                assert.equal(2, #pickups)
                assert.same({}, said)
            end)

            it("cancels an active emptying silently and starts nothing", function()
                Sorter.Empty(1)
                Sorter.Empty(1)
                assert.is_false(Sorter.IsActive())
                assert.same({}, said)
                settle()
                assert.equal(2, #pickups)
            end)

            it("cancels an active sort silently and starts nothing, also on an empty bag", function()
                slots = { item(0, 1, "JUNK", 30), item(0, 2, "QUEST", 10), empty(1, 1) }
                Sorter.Start()
                assert.is_true(Sorter.IsActive())
                Sorter.Empty(1)
                assert.is_false(Sorter.IsActive())
                assert.same({}, said)
                assert.equal(2, #pickups)
            end)

            it("is cancelled silently by the sort button", function()
                Sorter.Empty(1)
                Sorter.Start()
                assert.is_false(Sorter.IsActive())
                assert.same({}, said)
                assert.equal(2, #pickups)
            end)

            it("says nothing about an empty bag, whatever else is wrong", function()
                slots = { empty(1, 1), empty(0, 1) }
                combat, shown, cursorOverride, waiting = true, false, true, true
                Sorter.Empty(1)
                assert.same({}, said)
                assert.same({}, pickups)
                assert.is_false(Sorter.IsActive())
            end)

            it("gives each start check its own message", function()
                combat = true
                Sorter.Empty(1)
                combat, cursorOverride = false, true
                Sorter.Empty(1)
                cursorOverride, shown = nil, false
                Sorter.Empty(1)
                shown, waiting = true, true
                Sorter.Empty(1)
                waiting = nil
                Sorter.Empty(1)
                waiting, ns.Compat.PickupItem = false, nil
                Sorter.Empty(1)
                assert.same({ "L:EMPTY_STOP_COMBAT", "L:EMPTY_STOP_CURSOR", "L:EMPTY_STOP_WINDOW",
                    "L:EMPTY_STOP_SPELL", "L:EMPTY_STOP_UNAVAILABLE", "L:EMPTY_STOP_UNAVAILABLE" }, said)
                assert.same({}, pickups)
                assert.equal(0, clears)
                assert.is_false(Sorter.IsActive())
            end)

            it("is unavailable while ns.Compat has no SpellWaiting", function()
                ns.Compat.SpellWaiting = nil
                Sorter.Empty(1)
                assert.same({ "L:EMPTY_STOP_UNAVAILABLE" }, said)
                assert.same({}, pickups)
            end)
        end)

        describe("IsEmptying", function()
            it("is true only while an emptying is active", function()
                assert.is_false(Sorter.IsEmptying())
                Sorter.Empty(1)
                assert.is_true(Sorter.IsEmptying())
                Sorter.Stop("WINDOW")
                assert.is_false(Sorter.IsEmptying()) -- the run keeps its job after the stop
                slots = room()
                Sorter.Empty(1)
                runToEnd()
                assert.is_false(Sorter.IsEmptying())
                slots = { item(0, 1, "JUNK", 30), item(0, 2, "QUEST", 10) }
                Sorter.Start()
                assert.is_true(Sorter.IsActive())
                assert.is_false(Sorter.IsEmptying())
            end)
        end)

        describe("messages", function()
            it("prints the emptying's text for each stop reason, and nothing for CANCELLED", function()
                for _, reason in ipairs({ "COMBAT", "COMBAT_STARTED", "CURSOR", "PLAYER", "CHANGED", "WINDOW",
                    "INTERACTION", "NOT_READY", "TIMEOUT", "STUCK", "UNAVAILABLE", "SPELL", "CANCELLED" }) do
                    said = {}
                    slots = room()
                    Sorter.Empty(1)
                    assert.is_true(Sorter.IsEmptying())
                    Sorter.Stop(reason)
                    assert.same(reason == "CANCELLED" and {} or { "L:EMPTY_STOP_" .. reason }, said)
                end
            end)

            it("returns to the sort's texts for a sort after an emptying", function()
                Sorter.Empty(1)
                Sorter.Stop("CANCELLED")
                slots = { item(0, 1, "JUNK", 30), item(0, 2, "QUEST", 10) }
                held = nil
                combat = true
                Sorter.Start()
                assert.same({ "L:SORT_STOP_COMBAT" }, said)
            end)

            it("says how many slots stayed occupied when the run is finished", function()
                slots = { item(1, 1, "MISC", 10), item(1, 2, "MISC", 20), item(1, 3, "MISC", 30), empty(0, 1) }
                Sorter.Empty(1)
                assert.same({}, said)
                settle()
                assert.same({ "L:EMPTY_LEFT 2" }, said)
                assert.is_false(Sorter.IsActive())
            end)

            it("says it at once when nothing has a place", function()
                slots = { item(0, 1, "MISC", 40), item(1, 1, "MISC", 10), item(1, 2, "MISC", 20) }
                Sorter.Empty(1)
                assert.same({ "L:EMPTY_LEFT 2" }, said)
                assert.same({}, pickups)
                assert.is_false(Sorter.IsActive())
            end)

            it("says nothing about slots left behind when the run is stopped", function()
                slots = { item(1, 1, "MISC", 10), item(1, 2, "MISC", 20), empty(0, 1) }
                Sorter.Empty(1)
                Sorter.Stop("CANCELLED")
                assert.same({}, said)
            end)
        end)

        describe("a waiting spell", function()
            it("stops a run that has another move to make, before any pickup", function()
                Sorter.Empty(1)
                waiting = true
                settle()
                assert.same({ "L:EMPTY_STOP_SPELL" }, said)
                assert.equal(2, #pickups)
                assert.is_false(Sorter.IsActive())
            end)

            it("is silent when the last move has emptied the bag", function()
                slots = { item(1, 1, "MISC", 10), empty(0, 1) }
                Sorter.Empty(1)
                waiting = true
                settle()
                assert.same({}, said)
                assert.is_false(Sorter.IsActive())
            end)

            it("is put into env for an emptying only", function()
                local envs = {}
                local function watch()
                    run.OnSettled = function(_, _, env)
                        envs[#envs + 1] = env
                        return { type = "wait" }
                    end
                end
                Sorter.Empty(1)
                watch()
                Sorter.OnBagsSettled()
                waiting = true
                Sorter.OnBagsSettled()
                waiting = nil
                Sorter.OnBagsSettled()
                Sorter.Stop("CANCELLED")
                slots = { item(0, 1, "JUNK", 30), item(0, 2, "QUEST", 10) }
                held = nil
                Sorter.Start() -- the sort after an emptying
                Sorter.OnBagsSettled()
                assert.same({
                    { inCombat = false, cursorBusy = false, canMove = true, windowShown = true,
                        spellWaiting = false },
                    { inCombat = false, cursorBusy = false, canMove = true, windowShown = true,
                        spellWaiting = true },
                    { inCombat = false, cursorBusy = false, canMove = true, windowShown = true },
                    { inCombat = false, cursorBusy = false, canMove = true, windowShown = true },
                }, envs)
            end)
        end)

        describe("loot in a slot of the move", function()
            it("in the vacated source slot gives CHANGED", function()
                Sorter.Empty(1)
                find(1, 1).facts = item(1, 1, "MISC", 99).facts
                settle()
                assert.same({ "L:EMPTY_STOP_CHANGED" }, said)
                assert.equal(2, #pickups)
            end)

            it("on the destination stack gives CHANGED", function()
                slots = { item(1, 1, "MISC", 10, { count = 5, maxStack = 20 }),
                    item(0, 1, "MISC", 10, { count = 3, maxStack = 20 }) }
                Sorter.Empty(1)
                find(0, 1).facts.count = 9
                settle()
                assert.same({ "L:EMPTY_STOP_CHANGED" }, said)
            end)
        end)

        describe("a refused move", function()
            it("refused at once is put back and the run goes on elsewhere", function()
                refuse = { [1] = true }
                Sorter.Empty(1)
                assert.same({ "1:1", "2:1", "1:1", "0:1" }, pickups)
                assert.equal(1, clears)
                assert.same({}, said)
                assert.is_true(Sorter.IsEmptying())
                assert.equal(1, #timers) -- one watchdog, for the move that went out
            end)

            it("refused without a word is dropped by the watchdog and the run goes on", function()
                ns.Compat.PickupItem = ignoredPickup
                Sorter.Empty(1)
                settle() -- nothing changed: the watchdog decides
                assert.equal(2, #pickups)
                timers[1].fn()
                assert.same({ "1:1", "2:1", "1:1", "0:1" }, pickups)
                assert.same({}, said)
                assert.equal(2, #timers)
                timers[1].fn() -- stale
                assert.equal(4, #pickups)
                assert.same({}, said)
                assert.is_true(Sorter.IsEmptying())
            end)

            it("everywhere ends the run with the number of items left", function()
                ns.Compat.PickupItem = ignoredPickup
                slots = { item(1, 1, "MISC", 10), empty(0, 1) }
                Sorter.Empty(1)
                timers[1].fn()
                assert.same({ "L:EMPTY_LEFT 1" }, said)
                assert.is_false(Sorter.IsActive())
            end)

            it("stops with TIMEOUT when a slot of the move is still locked", function()
                Sorter.Empty(1)
                timers[1].fn()
                assert.same({ "L:EMPTY_STOP_TIMEOUT" }, said)
                assert.is_false(Sorter.IsActive())
            end)

            it("with the item's slot still locked waits under a watchdog of its own", function()
                ns.Compat.ClearCursor = function()
                    clears = clears + 1
                    held = nil -- the item is back, its slot not yet unlocked
                end
                refuse = { [1] = true }
                Sorter.Empty(1)
                assert.same({ "1:1", "2:1" }, pickups)
                assert.is_true(Sorter.IsEmptying())
                assert.equal(1, #timers)
                assert.equal(3, timers[1].seconds)
                timers[1].fn()
                assert.same({ "L:EMPTY_STOP_TIMEOUT" }, said)
                assert.is_false(Sorter.IsActive())
            end)
        end)

        it("updates the sort button when a run starts and when it is cancelled", function()
            Sorter.Empty(1)
            assert.equal(1, updates)
            Sorter.Empty(1)
            assert.equal(2, updates)
        end)

        -- Amendment (research R12, R13): the begin and end of an emptying.
        describe("begin and end", function()
            local calls

            before_each(function()
                calls = {}
                function ns.UI.Refresh(self)
                    assert.equal(ns.UI, self) -- colon call
                    calls[#calls + 1] = {
                        active = Sorter.IsActive(), emptying = Sorter.IsEmptying(),
                        said = #said, last = Sorter.LastBag(),
                    }
                end
            end)

            -- One item in bag 1 and one free slot for it.
            local function single()
                return { item(1, 1, "MISC", 10), empty(0, 1) }
            end

            -- Bag 1 empty with its two slots, and a sort to do that stays in the backpack.
            local function unsorted()
                return { item(0, 1, "JUNK", 30), item(0, 2, "QUEST", 10), empty(1, 1), empty(1, 2) }
            end

            -- Bag 1 has been emptied and its order applies.
            local function emptied()
                slots = room()
                Sorter.Empty(1)
                runToEnd()
                assert.equal(1, Sorter.LastBag())
                calls = {}
            end

            local function assertOneRefresh(last)
                assert.equal(1, #calls)
                assert.is_false(calls[1].active)
                assert.is_false(calls[1].emptying)
                assert.equal(#said, calls[1].said) -- after the message
                assert.equal(last, calls[1].last)
                assert.equal(last, Sorter.LastBag())
            end

            describe("the one Refresh", function()
                it("comes when the run is finished, and not before", function()
                    Sorter.Empty(1)
                    assert.equal(0, #calls)
                    settle()
                    assert.equal(0, #calls)
                    settle()
                    assertOneRefresh(1)
                    settle()
                    timers[#timers].fn()
                    assert.equal(1, #calls)
                end)

                it("comes after the number of items left", function()
                    slots = { item(1, 1, "MISC", 10), item(1, 2, "MISC", 20), empty(0, 1) }
                    Sorter.Empty(1)
                    settle()
                    assert.same({ "L:EMPTY_LEFT 1" }, said)
                    assertOneRefresh(nil)
                end)

                it("comes once for each stop reason, after its message", function()
                    for _, reason in ipairs({ "COMBAT", "COMBAT_STARTED", "CURSOR", "PLAYER", "CHANGED", "WINDOW",
                        "INTERACTION", "NOT_READY", "TIMEOUT", "STUCK", "UNAVAILABLE", "SPELL", "CANCELLED" }) do
                        said, calls, held = {}, {}, nil
                        slots = room()
                        Sorter.Empty(1)
                        assert.equal(0, #calls)
                        Sorter.Stop(reason)
                        assertOneRefresh(nil)
                        Sorter.Stop(reason)
                        settle()
                        assert.equal(1, #calls)
                    end
                end)

                it("comes when the run stops by itself", function()
                    Sorter.Empty(1)
                    waiting = true
                    settle()
                    assert.same({ "L:EMPTY_STOP_SPELL" }, said)
                    assertOneRefresh(nil)
                    waiting, said, calls, held = false, {}, {}, nil
                    slots = room()
                    Sorter.Empty(1)
                    Sorter.OnLockChanged(nil, nil)
                    assert.same({ "L:EMPTY_STOP_PLAYER" }, said)
                    assertOneRefresh(nil)
                end)

                it("comes when the sort button cancels", function()
                    Sorter.Empty(1)
                    Sorter.Start()
                    assert.same({}, said)
                    assertOneRefresh(nil)
                end)

                it("comes when a bag button cancels", function()
                    for _, bag in ipairs({ 1, 2 }) do
                        calls, held = {}, nil
                        slots = room()
                        Sorter.Empty(1)
                        Sorter.Empty(bag)
                        assertOneRefresh(nil)
                    end
                end)

                it("comes when the watchdog stops the run", function()
                    Sorter.Empty(1)
                    timers[1].fn()
                    assert.same({ "L:EMPTY_STOP_TIMEOUT" }, said)
                    assertOneRefresh(nil)
                    timers[1].fn()
                    assert.equal(1, #calls)
                end)

                it("comes when the watchdog drops the last move", function()
                    ns.Compat.PickupItem = ignoredPickup
                    slots = single()
                    Sorter.Empty(1)
                    settle()
                    assert.equal(0, #calls)
                    timers[1].fn()
                    assertOneRefresh(nil)
                end)

                it("comes once when a refused drop ends the run inside the first handle", function()
                    refuse = true
                    slots = single()
                    Sorter.Empty(1)
                    assert.same({ "L:EMPTY_LEFT 1" }, said)
                    assertOneRefresh(nil)
                    assert.equal(0, #timers)
                end)

                it("comes once when the cursor stays busy after a refused drop", function()
                    refuse = true
                    ns.Compat.ClearCursor = function() clears = clears + 1 end
                    Sorter.Empty(1)
                    assert.same({ "L:EMPTY_STOP_CURSOR" }, said)
                    assertOneRefresh(nil)
                end)

                it("comes once when the run is stopped from inside a pickup", function()
                    ns.Compat.PickupItem = function(bag, index)
                        gamePickup(bag, index)
                        Sorter.Stop("INTERACTION")
                    end
                    Sorter.Empty(1)
                    assert.same({ "L:EMPTY_STOP_INTERACTION" }, said)
                    assert.equal(1, #calls)
                    assert.is_false(calls[1].active)
                end)

                it("comes once for a run that started by waiting for a lock", function()
                    slots = room()
                    find(1, 1).facts.locked = true
                    Sorter.Empty(1)
                    assert.is_true(Sorter.IsEmptying())
                    assert.equal(0, #calls)
                    timers[1].fn()
                    assertOneRefresh(nil)
                end)

                it("does not come for a click that begins no run", function()
                    combat = true
                    Sorter.Empty(1) -- refused start
                    combat = false
                    slots = { empty(1, 1), empty(0, 1) }
                    Sorter.Empty(1) -- empty bag
                    Sorter.Empty(3) -- no bag
                    slots = { item(0, 1, "MISC", 40), item(1, 1, "MISC", 10), item(1, 2, "MISC", 20) }
                    Sorter.Empty(1) -- nothing has a place
                    assert.same({ "L:EMPTY_STOP_COMBAT", "L:EMPTY_LEFT 2" }, said)
                    assert.equal(0, #calls)
                end)

                it("does not come for a sort, however it ends", function()
                    slots = unsorted()
                    Sorter.Start()
                    runToEnd()
                    slots, held = unsorted(), nil
                    Sorter.Start()
                    Sorter.Start() -- cancel
                    slots, held = unsorted(), nil
                    Sorter.Start()
                    Sorter.Empty(1) -- cancel
                    slots, held = unsorted(), nil
                    Sorter.Start()
                    Sorter.Stop("INTERACTION")
                    slots, held = unsorted(), nil
                    Sorter.Start()
                    timers[#timers].fn()
                    combat = true
                    Sorter.Start()
                    assert.is_false(Sorter.IsActive())
                    assert.equal(0, #calls)
                end)

                it("does not come for the sort that follows an emptying", function()
                    Sorter.Empty(1)
                    Sorter.Start() -- cancel
                    calls, held = {}, nil
                    slots = unsorted()
                    Sorter.Start()
                    runToEnd()
                    assert.equal(0, #calls)
                end)

                it("is not needed: an end is nil-safe without ns.UI or Refresh", function()
                    ns.UI.Refresh = nil
                    Sorter.Empty(1)
                    assert.has_no.errors(function() Sorter.Stop("CANCELLED") end)
                    slots, held = room(), nil
                    Sorter.Empty(1)
                    ns.UI = nil
                    assert.has_no.errors(runToEnd)
                    assert.equal(1, Sorter.LastBag())
                    assert.has_no.errors(Sorter.WindowClosed)
                    assert.is_nil(Sorter.LastBag())
                end)
            end)

            describe("LastBag", function()
                it("is nil without an order, and then reads nothing", function()
                    assert.is_nil(Sorter.LastBag())
                    Sorter.OnBagsSettled()
                    assert.equal(0, orderedCalls)
                end)

                it("is set after a stop that finds the bag empty", function()
                    slots = single()
                    Sorter.Empty(1) -- the scan already shows the move
                    Sorter.Stop("CANCELLED")
                    assertOneRefresh(1)
                end)

                it("is not set for a specialty bag", function()
                    local o = { specialty = true, family = 1 }
                    slots = { item(1, 1, "MISC", 10, o), empty(0, 1) }
                    Sorter.Empty(1)
                    runToEnd()
                    assert.same({ 0, 10 }, arrangement())
                    assertOneRefresh(nil)
                end)

                it("is not set when the window ends the run", function()
                    slots = single()
                    Sorter.Empty(1)
                    Sorter.Stop("WINDOW")
                    assertOneRefresh(nil)
                end)

                it("is not set when the last move is still settling, nor once the bag turns out empty", function()
                    ns.Compat.PickupItem = ignoredPickup
                    slots = single()
                    Sorter.Empty(1)
                    Sorter.Stop("CANCELLED")
                    assertOneRefresh(nil)
                    find(1, 1).facts = nil
                    Sorter.OnBagsSettled()
                    assert.is_nil(Sorter.LastBag())
                    assert.equal(1, #calls)
                end)

                it("is ended by an item, also one that leaves again", function()
                    emptied()
                    find(1, 1).facts = item(1, 1, "MISC", 99).facts
                    Sorter.OnBagsSettled()
                    find(1, 1).facts = nil
                    Sorter.OnBagsSettled()
                    assert.is_nil(Sorter.LastBag())
                    assert.equal(0, #calls)
                end)

                it("is ended by another size", function()
                    emptied()
                    slots[#slots + 1] = empty(1, 3)
                    assert.is_nil(Sorter.LastBag())
                    table.remove(slots)
                    assert.is_nil(Sorter.LastBag())
                end)

                it("is ended by a missing bag", function()
                    emptied()
                    local before = slots
                    slots = { empty(0, 1) }
                    assert.is_nil(Sorter.LastBag())
                    slots = before
                    assert.is_nil(Sorter.LastBag())
                end)

                it("is ended by a specialty bag of the same size", function()
                    emptied()
                    find(1, 1).specialty, find(1, 2).specialty = true, true
                    assert.is_nil(Sorter.LastBag())
                end)

                it("is ended by the next run", function()
                    emptied()
                    Sorter.Empty(2)
                    assert.is_true(Sorter.IsEmptying())
                    assert.is_nil(Sorter.LastBag())
                    Sorter.Stop("CANCELLED")
                    assert.is_nil(Sorter.LastBag())
                end)

                it("is ended by WindowClosed", function()
                    emptied()
                    Sorter.WindowClosed()
                    assert.is_nil(Sorter.LastBag())
                end)

                it("is kept by a refused start and a click on the empty bag", function()
                    emptied()
                    combat = true
                    Sorter.Empty(2)
                    combat = false
                    Sorter.Empty(1)
                    assert.same({ "L:EMPTY_STOP_COMBAT" }, said)
                    assert.equal(1, Sorter.LastBag())
                    assert.equal(0, #calls)
                end)

                it("is kept by loot elsewhere", function()
                    emptied()
                    find(0, 1).facts = item(0, 1, "MISC", 99).facts
                    Sorter.OnBagsSettled()
                    assert.equal(1, Sorter.LastBag())
                end)

                it("is kept by a sort that leaves the bag alone", function()
                    emptied()
                    slots = unsorted()
                    Sorter.Start()
                    runToEnd()
                    assert.equal(1, Sorter.LastBag())
                    assert.equal(0, #calls)
                end)
            end)

            describe("WindowClosed", function()
                it("during an emptying stops it, with one Refresh", function()
                    slots = single()
                    Sorter.Empty(1)
                    Sorter.WindowClosed()
                    assert.same({ "L:EMPTY_STOP_WINDOW" }, said)
                    assertOneRefresh(nil)
                end)

                it("after an emptying ends the order, with one Refresh", function()
                    emptied()
                    Sorter.WindowClosed()
                    assertOneRefresh(nil)
                    Sorter.WindowClosed()
                    assert.equal(1, #calls)
                end)

                it("with neither does nothing", function()
                    Sorter.WindowClosed()
                    assert.same({}, said)
                    assert.equal(0, #calls)
                    assert.equal(0, orderedCalls)
                end)

                it("during a sort while an order applies: the sort's message and exactly one Refresh", function()
                    emptied()
                    slots = unsorted()
                    Sorter.Start()
                    Sorter.WindowClosed()
                    assert.same({ "L:SORT_STOP_WINDOW" }, said)
                    assertOneRefresh(nil)
                end)

                it("during a sort without an order: the message and no Refresh", function()
                    slots = unsorted()
                    Sorter.Start()
                    Sorter.WindowClosed()
                    assert.same({ "L:SORT_STOP_WINDOW" }, said)
                    assert.is_false(Sorter.IsActive())
                    assert.equal(0, #calls)
                end)
            end)
        end)
    end)
end)
