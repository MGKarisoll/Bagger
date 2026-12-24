-- Decision logic for the bag-opening hooks (T023). Pure: no WoW API calls.
-- See specs/001-combined-bag-categories/contracts/ui-window.md § Hook behaviour.
local _, ns = ...

local Hooks = {}
ns.Hooks = Hooks

-- Hooked function -> action. "hide" means a Close* call: it hides only a window the game opened.
Hooks.HOOK_NAMES = {
    "ToggleBackpack", "ToggleBag", "ToggleAllBags",
    "OpenBackpack", "OpenBag", "OpenAllBags",
    "CloseBackpack", "CloseBag", "CloseAllBags",
    "ToggleKeyRing", -- absent on WoW Forever (R14): then recorded in UI.missingHooks, not hooked
}

local ACTION = {
    ToggleBackpack = "toggle", ToggleBag = "toggle", ToggleAllBags = "toggle",
    OpenBackpack = "show", OpenBag = "show", OpenAllBags = "show",
    CloseBackpack = "hide", CloseBag = "hide", CloseAllBags = "hide",
    ToggleKeyRing = "toggle",
}

local BY_BAG_ID = { ToggleBag = true, OpenBag = true, CloseBag = true }
local BACKPACK = { ToggleBackpack = true, OpenBackpack = true, CloseBackpack = true }

--- Map a hooked call to its action, or nil when it must be ignored.
-- @param name       hooked function name
-- @param arg        first argument of the call (bag ID, or forceOpen for OpenAllBags)
-- @param hasToggleAll whether this build has ToggleAllBags
-- @param numBagSlots NUM_BAG_SLOTS (bags 0..numBagSlots are carried-inventory bags)
-- @param keyringBag ns.Compat.KeyringBag() or nil; also accepted as a bag ID (FR-020)
function Hooks.ActionFor(name, arg, hasToggleAll, numBagSlots, keyringBag)
    local action = ACTION[name]
    if not action then
        return nil
    end
    if name == "ToggleKeyRing" then
        return keyringBag ~= nil and action or nil
    end
    if BY_BAG_ID[name] then
        if type(arg) ~= "number" then
            return nil
        end
        if arg ~= keyringBag and (arg < 0 or arg > numBagSlots) then
            return nil
        end
    elseif BACKPACK[name] then
        -- bag 0, always intercepted
        return action
    elseif name == "OpenAllBags" and not hasToggleAll and not arg then
        -- Without ToggleAllBags the open-all key calls OpenAllBags() with no argument.
        return "toggle"
    end
    return action
end

--- Bag ID of a default container frame. Client builds expose it differently, so try
-- GetBagID(), .bagID, then GetID(), skipping missing or nil/non-numeric results.
-- @return number or nil
function Hooks.BagIdOf(frame)
    if type(frame) ~= "table" then
        return nil
    end
    if type(frame.GetBagID) == "function" then
        local ok, id = pcall(frame.GetBagID, frame)
        if ok and type(id) == "number" then
            return id
        end
    end
    if type(frame.bagID) == "number" then
        return frame.bagID
    end
    if type(frame.GetID) == "function" then
        local ok, id = pcall(frame.GetID, frame)
        if ok and type(id) == "number" then
            return id
        end
    end
    return nil
end

--- Whether a default container frame must be hidden while Bagger is active: it is shown and
-- carries a carried-inventory bag (0..numBagSlots) or the keyring bag (keyringBag, may be
-- nil). Never bank bags, or a protected frame during combat. Frames with an unknown bag ID
-- are left alone.
function Hooks.ShouldHideDefault(frame, numBagSlots, inCombat, keyringBag)
    if type(frame) ~= "table" or not frame:IsShown() then
        return false
    end
    local id = Hooks.BagIdOf(frame)
    if not id or (id ~= keyringBag and (id < 0 or id > numBagSlots)) then
        return false
    end
    if inCombat and frame:IsProtected() then
        return false
    end
    return true
end

--- A decider remembers the window state across the nested hooks of one GetTime() tick.
function Hooks.NewDecider()
    local d = {
        openedByGame = false, -- FR-002a
    }
    local tick, baseShown, baseOpened
    local heldTick -- the tick for which the window keeps its visibility (008), or nil

    --- Decide the window's visibility for one hook call.
    -- @param action "toggle" | "show" | "hide"
    -- @param now    GetTime()
    -- @param shown  whether the window is currently shown
    -- @return the visibility the window should have after this hook
    function d.Apply(_, action, now, shown)
        if now == heldTick then
            return shown -- held: nothing of the decider's state changes
        end
        if now ~= tick then
            tick, baseShown, baseOpened = now, shown, d.openedByGame
        end
        local target
        if action == "toggle" then
            target = not baseShown
        elseif action == "show" then
            target = true
        else -- "hide": only a window the game opened
            if baseOpened then
                target = false
            else
                target = baseShown
            end
        end
        if target and not baseShown then
            d.openedByGame = (action == "show")
        elseif not target then
            d.openedByGame = false
        else
            d.openedByGame = baseOpened
        end
        return target
    end

    --- Keep the window as it is, shown or hidden, for the rest of the tick `now` (008 FR-005).
    -- The hold ends by itself with the next tick.
    function d.Hold(_, now)
        heldTick = now
    end

    --- Record a player-driven change (/bagger, toggle, close button, Escape).
    -- Anything that hides the window or newly shows it counts as the player's doing.
    function d.Manual(_, visible, wasShown)
        tick = nil
        if not visible or not wasShown then
            d.openedByGame = false
        end
    end

    return d
end

return Hooks
