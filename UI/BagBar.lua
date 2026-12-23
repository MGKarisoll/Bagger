-- BagBar: tells ItemButtons which bag glows while the mouse is on one of the game's bag bar
-- buttons. See specs/007-bag-hover-highlight/contracts/bag-hover.md § ns.BagBar and research R2,
-- R6. Blizzard's buttons only get HookScript handlers: never re-scripted, shown, hidden or moved.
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
        end
    end

    local window = ns.UI.BuildFrame()
    window:HookScript("OnShow", function()
        tracker:Open(nil)
        apply()
    end)
    window:HookScript("OnHide", function()
        tracker:Close()
        apply()
    end)
end
