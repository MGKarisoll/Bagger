-- BagBar: what Bagger adds to the game's bag bar buttons. It tells ItemButtons which bag glows while
-- the mouse is on one of them (007), and starts an emptying on Shift+right-click on a bag's button
-- with the window open (008). See specs/007-bag-hover-highlight/contracts/bag-hover.md § ns.BagBar
-- and research R2, R6, and specs/008-shift-right-click-empty-bag/contracts/empty-bag.md
-- § ns.BagHover, ns.BagBar and research R1, R2. Blizzard's buttons only get HookScript handlers:
-- never re-scripted, shown, hidden or moved.
local _, ns = ...

local BagBar = {}
ns.BagBar = BagBar

BagBar.found = {} -- { source = HoverSource, button = frame } of the buttons this client has

local installed = false
local tracker

local function apply()
    ns.ItemButtons.SetGlowBag(tracker:GlowBag(ns.Compat.KeyringBag()))
end

local function usable(button)
    return type(button) == "table" and type(button.HookScript) == "function"
        and type(button.IsMouseOver) == "function"
end

-- False when the call errors, which includes a missing method.
local function ask(frame, method)
    local ok, answer = pcall(frame[method], frame)
    return ok and answer
end

-- The source whose button the mouse is on, or nil. Covered buttons still report IsMouseOver (gate
-- G2c), so the window answers first: with the mouse on it, no button is asked (research R3).
local function underMouse(window)
    if ask(window, "IsMouseOver") then
        return nil
    end
    for _, entry in ipairs(BagBar.found) do
        if ask(entry.button, "IsVisible") and ask(entry.button, "IsMouseOver") then
            return entry.source
        end
    end
    return nil
end

-- False when a hook cannot be added. OnEnter goes last, so a dropped source can never start a glow
-- that nothing would end.
local function hook(button, source)
    local function enter()
        tracker:Enter(source)
        apply()
    end
    local function leave()
        tracker:Leave(source)
        apply()
    end
    -- OnHide: a button hidden under the mouse may get no OnLeave.
    return pcall(button.HookScript, button, "OnLeave", leave)
        and pcall(button.HookScript, button, "OnHide", leave)
        and pcall(button.HookScript, button, "OnEnter", enter)
end

-- The emptying click (008). PreClick runs before the game's own handler, so the window is read as
-- it was at the click, and the hold is in place before the game's bag calls of the same tick. A
-- failure only leaves this button without the click: its hover hooks stay.
local function hookClick(button, bag)
    pcall(button.HookScript, button, "PreClick", function(_, mouseButton)
        if mouseButton ~= "RightButton" or not ns.Compat.OnlyShiftDown()
            or not ns.UI.BuildFrame():IsShown() then -- built by then: the same frame
            return
        end
        ns.UI.HoldWindow()
        ns.Sorter.Empty(bag)
    end)
end

-- Once, at login, after the window exists.
function BagBar.Install()
    if installed then
        return
    end
    installed = true
    tracker = ns.BagHover.NewTracker()

    for _, source in ipairs(ns.BagHover.Sources(NUM_BAG_SLOTS, NUM_REAGENTBAG_SLOTS)) do
        local button = _G[source.name]
        if usable(button) and hook(button, source) then
            BagBar.found[#BagBar.found + 1] = { source = source, button = button }
            if ns.BagHover.CanEmpty(source) then
                hookClick(button, source.bag)
            end
        end
    end

    local window = ns.UI.BuildFrame()
    window:HookScript("OnShow", function()
        -- No OnEnter fires for a window that opens under a resting mouse.
        tracker:Open(underMouse(window))
        apply()
    end)
    window:HookScript("OnHide", function()
        tracker:Close()
        apply()
    end)
end
