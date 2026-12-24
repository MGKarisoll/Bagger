-- Sorter: drives one run, a sort (003) or an emptying of one bag (008). The WoW-facing half:
-- ns.Sort decides what to move, this file performs it and listens for the events that end a run.
-- See specs/003-sort-bags-button/contracts/sort.md § ns.Sorter, research R2, R6, R13, and
-- specs/008-shift-right-click-empty-bag/contracts/empty-bag.md § ns.Sorter, research R6, R7, R9.
-- Rules kept here (Principles II-IV): a run starts only from a player's click, through
-- Sorter.Start (the sort button) or Sorter.Empty (a bag's button); the only item calls are
-- ns.Compat.PickupItem, as a pair per move, and one ns.Compat.ClearCursor after a drop the game
-- refused; no OnUpdate, no hook, no secure frame.
local _, ns = ...

local Sorter = {}
ns.Sorter = Sorter

local WATCHDOG_SECONDS = 3

local run            -- the ns.Sort run, created at the first start of either kind
local performing = false  -- true while this file issues its own pickup pairs

local function isActive()
    return run ~= nil and run:IsActive()
end

local function ensureRun()
    if not run then
        run = ns.Sort.NewRun()
    end
end

-- run.job stays set after a run has ended, until the next start.
local function isEmptyingRun()
    return run ~= nil and run.job ~= nil
end

-- Built fresh for every call into the run. `emptying` adds spellWaiting, which a sort never reads.
local function currentEnv(emptying)
    local compat = ns.Compat
    local frame = BaggerFrame
    local env = {
        inCombat = InCombatLockdown ~= nil and InCombatLockdown() and true or false,
        cursorBusy = compat.CursorBusy() and true or false,
        canMove = compat.PickupItem ~= nil,
        windowShown = frame ~= nil and frame:IsShown() and true or false,
    }
    -- true, false or nil: nil (also while Compat has no such function) means "cannot tell".
    if emptying and compat.SpellWaiting then
        env.spellWaiting = compat.SpellWaiting()
    end
    return env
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
-- Returns the action of run:OnRefused when the game refused a drop, else nil.
local function performMoves(moves)
    local compat = ns.Compat
    local pickup = compat.PickupItem
    if not pickup then
        return run:Stop("UNAVAILABLE")
    end
    local refusedMove
    -- Lock events raised by these calls arrive while an item is on the cursor; they are our
    -- own and are not passed to the run (see OnLockChanged).
    performing = true
    for i = 1, #moves do
        local move = moves[i]
        pickup(move.fromBag, move.fromSlot)
        pickup(move.toBag, move.toSlot)
        -- The cursor was empty before the pair, so an item on it now is the one just picked
        -- up: the game refused the drop. Put it back and issue nothing more (research R13).
        if compat.CursorBusy() then
            compat.ClearCursor()
            refusedMove = move
            break
        end
    end
    performing = false
    if refusedMove then
        return run:OnRefused(currentSlots(), currentEnv(isEmptyingRun()), refusedMove)
    end
    return nil
end

-- A finished emptying says how many slots of its bag are still occupied, if any (008 FR-016).
local function sayLeft()
    local left = ns.Empty.Count(currentSlots(), run.job.bag)
    if left > 0 then
        ns.Core.Say(ns.L.EMPTY_LEFT:format(left))
    end
end

local armWatchdog

-- Performs an action returned by the run, and any action that follows from performing it.
local function handle(action)
    while action do
        local kind = action.type
        local nextAction
        if kind == "move" then
            nextAction = performMoves(action.moves)
            if nextAction == nil then
                armWatchdog()
            end
        elseif kind == "wait" then
            if action.locked then
                armWatchdog()
            end
        elseif kind == "stop" then
            -- A cancelled run says nothing (FR-013).
            if action.reason ~= "CANCELLED" then
                local prefix = isEmptyingRun() and "EMPTY_STOP_" or "SORT_STOP_"
                ns.Core.Say(ns.L[prefix .. tostring(action.reason)])
            end
        elseif kind == "done" and isEmptyingRun() then
            sayLeft() -- a finished sort says nothing
        end
        action = nextAction
    end
    updateButton()
end

-- One watchdog per wait, for a move that never settles or a slot that stays locked: the run
-- decides what becomes of it. A callback whose token is no longer the run's does nothing.
function armWatchdog()
    if not (C_Timer and C_Timer.After) then
        return
    end
    local token = run.token
    C_Timer.After(WATCHDOG_SECONDS, function()
        if run.token == token then
            handle(run:OnTimeout(currentSlots(), currentEnv(isEmptyingRun())))
        end
    end)
end

-- The sort button's click handler, and the only way a sort begins (FR-004). While a run of
-- either kind is active the click cancels it instead.
function Sorter.Start()
    ensureRun()
    handle(run:Start(currentSlots(), currentEnv(false)))
end

-- The only way an emptying of `bag` begins (008), from the click on that bag's button. While a
-- run of either kind is active the click cancels it instead. A slot without a bag and an empty
-- bag do nothing and say nothing.
function Sorter.Empty(bag)
    local slots = currentSlots()
    local occupied, total = ns.Empty.Count(slots, bag)
    if total == 0 then
        return
    end
    if isActive() then
        Sorter.Stop("CANCELLED")
        return
    end
    if occupied == 0 then
        return
    end
    ensureRun()
    local job = ns.Empty.NewJob(bag, ns.Compat.HasItemFamily and true or false)
    handle(run:Start(slots, currentEnv(true), job))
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

function Sorter.IsEmptying()
    return isActive() and isEmptyingRun()
end

-- Called by ns.Inventory at the end of a Flush that rescanned a bag, on every bag update during
-- normal play: returns at once, before anything is built, when no run is active (Principle IV).
function Sorter.OnBagsSettled()
    if not isActive() or performing then
        return
    end
    handle(run:OnSettled(currentSlots(), currentEnv(isEmptyingRun())))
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
    handle(run:OnLock(slots, currentEnv(isEmptyingRun()), bag, slot, locked))
end

-- Stop events (research R6). Core login step, after Inventory.RegisterEvents.
local INTERACTION_EVENTS = { "MERCHANT_SHOW", "MERCHANT_CLOSED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
    "MAIL_SHOW", "MAIL_CLOSED", "TRADE_SHOW", "TRADE_CLOSED" }

local eventFrame

function Sorter.RegisterEvents()
    if eventFrame then
        return
    end
    eventFrame = CreateFrame("Frame")
    eventFrame:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            Sorter.Stop("COMBAT_STARTED")
        else
            Sorter.Stop("INTERACTION")
        end
    end)
    -- Each name under pcall: one this client rejects is skipped (gate G4 found none).
    pcall(eventFrame.RegisterEvent, eventFrame, "PLAYER_REGEN_DISABLED")
    for i = 1, #INTERACTION_EVENTS do
        pcall(eventFrame.RegisterEvent, eventFrame, INTERACTION_EVENTS[i])
    end
end
