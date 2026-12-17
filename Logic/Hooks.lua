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
}

local ACTION = {
    ToggleBackpack = "toggle", ToggleBag = "toggle", ToggleAllBags = "toggle",
    OpenBackpack = "show", OpenBag = "show", OpenAllBags = "show",
    CloseBackpack = "hide", CloseBag = "hide", CloseAllBags = "hide",
}

local BY_BAG_ID = { ToggleBag = true, OpenBag = true, CloseBag = true }
local BACKPACK = { ToggleBackpack = true, OpenBackpack = true, CloseBackpack = true }

--- Map a hooked call to its action, or nil when it must be ignored.
-- @param name       hooked function name
-- @param arg        first argument of the call (bag ID, or forceOpen for OpenAllBags)
-- @param hasToggleAll whether this build has ToggleAllBags
-- @param numBagSlots NUM_BAG_SLOTS (bags 0..numBagSlots are carried-inventory bags)
function Hooks.ActionFor(name, arg, hasToggleAll, numBagSlots)
    local action = ACTION[name]
    if not action then
        return nil
    end
    if BY_BAG_ID[name] then
        if type(arg) ~= "number" or arg < 0 or arg > numBagSlots then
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

--- A decider remembers the window state across the nested hooks of one GetTime() tick.
function Hooks.NewDecider()
    local d = {
        openedByGame = false, -- FR-002a
    }
    local tick, baseShown, baseOpened

    --- Decide the window's visibility for one hook call.
    -- @param action "toggle" | "show" | "hide"
    -- @param now    GetTime()
    -- @param shown  whether the window is currently shown
    -- @return the visibility the window should have after this hook
    function d.Apply(_, action, now, shown)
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
