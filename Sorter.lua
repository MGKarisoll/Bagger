-- Sorter: drives one sort run (003). The WoW-facing half of the sort button: ns.Sort decides
-- what to move, this file performs it and listens for the events that end a run.
-- See specs/003-sort-bags-button/contracts/sort.md § ns.Sorter, research R2, R6, R13.
-- Rules kept here (Principles II-IV): a run starts only from Sorter.Start (the button's click);
-- the only item call is ns.Compat.PickupItem, as a pair per move; no OnUpdate, no hook, no secure
-- frame.
local _, ns = ...

local Sorter = {}
ns.Sorter = Sorter

local run            -- the ns.Sort run, created at the first Start
local performing = false  -- true while this file issues its own pickup pairs

local function isActive()
    return run ~= nil and run:IsActive()
end

-- Built fresh for every call into the run.
local function currentEnv()
    local compat = ns.Compat
    local frame = BaggerFrame
    return {
        inCombat = InCombatLockdown ~= nil and InCombatLockdown() and true or false,
        cursorBusy = compat.CursorBusy() and true or false,
        canMove = compat.PickupItem ~= nil,
        windowShown = frame ~= nil and frame:IsShown() and true or false,
    }
end

-- The scan the window shows (FR-014).
local function currentSlots()
    return ns.Inventory:OrderedSlots()
end

local function updateButton()
    local UI = ns.UI
    if UI and UI.UpdateSortButton then
        UI.UpdateSortButton()
    end
end

-- Issues the batch: for each move a pickup of the source slot, then of the destination slot.
-- Returns an action to perform next, or nil.
local function performMoves(moves)
    local compat = ns.Compat
    local pickup = compat.PickupItem
    if not pickup then
        return run:Stop("UNAVAILABLE")
    end
    -- Lock events raised by these calls arrive while an item is on the cursor; they are our
    -- own and are not passed to the run (see OnLockChanged).
    performing = true
    for i = 1, #moves do
        local move = moves[i]
        pickup(move.fromBag, move.fromSlot)
        pickup(move.toBag, move.toSlot)
    end
    performing = false
    return nil
end

-- Performs an action returned by the run, and any action that follows from performing it.
local function handle(action)
    while action do
        local kind = action.type
        local nextAction
        if kind == "move" then
            nextAction = performMoves(action.moves)
        elseif kind == "stop" then
            -- A cancelled run says nothing (FR-013); neither does a finished one ("done").
            if action.reason ~= "CANCELLED" then
                ns.Core.Say(ns.L["SORT_STOP_" .. tostring(action.reason)])
            end
        end
        action = nextAction
    end
    updateButton()
end

-- The sort button's click handler, and the only way a run begins (FR-004). While a run is
-- active the click cancels it instead.
function Sorter.Start()
    if not run then
        run = ns.Sort.NewRun()
    end
    handle(run:Start(currentSlots(), currentEnv()))
end

-- Ends the active run and prints the reason's message; does nothing when idle.
function Sorter.Stop(reason)
    if not isActive() then
        return
    end
    handle(run:Stop(reason))
end

function Sorter.IsActive()
    return isActive()
end

-- Called by ns.Inventory at the end of a Flush that rescanned a bag, on every bag update during
-- normal play: returns at once, before anything is built, when no run is active (Principle IV).
function Sorter.OnBagsSettled()
    if not isActive() or performing then
        return
    end
    handle(run:OnSettled(currentSlots(), currentEnv()))
end

-- Called by ns.Inventory after it re-read the slot; `slot` is nil for equipped gear.
function Sorter.OnLockChanged(bag, slot)
    if not isActive() or performing then
        return
    end
    local slots = currentSlots()
    local locked = false
    if slot ~= nil then
        for i = 1, #slots do
            local rec = slots[i]
            if rec.bag == bag and rec.slot == slot then
                locked = rec.facts ~= nil and rec.facts.locked == true
                break
            end
        end
    end
    handle(run:OnLock(slots, currentEnv(), bag, slot, locked))
end
