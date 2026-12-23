-- Core: the single event frame, SavedVariables migration, login step list and /bagger.
-- See specs/001-combined-bag-categories/contracts/modules.md § Slash command.
local addonName, ns = ...

local Core = {}
ns.Core = Core

local function say(msg)
    print("|cff66ccffBagger|r " .. tostring(msg))
end
-- Chat line with the addon's prefix; used by ns.Sorter for its stop messages (003).
Core.Say = say

-- Ordered login steps (run on PLAYER_LOGIN, T025). Each runs under pcall, so one broken module
-- reports a one-line error and the rest still start. Order matters:
--   Init            holders + button pool (out of combat only)
--   BuildFrame      the window must exist before anything is placed on it
--   Money.Init      footer money display, parented to BaggerFrame, so after BuildFrame
--   ScanAll         fill ns.Inventory.slots so Refresh has data
--   Refresh         first full layout, so every button is positioned before the window opens;
--                   in combat (/reload while fighting) it only sets layoutPending, and
--                   PLAYER_REGEN_ENABLED finishes it
--   RestorePosition after Refresh: Refresh sets the layout scale, and the anchor is stored in
--                   scaled units (Frame.lua re-applies it itself only when the scale changes)
--   InstallHooks    bag-opening post-hooks, once the frame exists
--   BagBar.Install  bag bar hover hooks and window show/hide hooks, after InstallHooks because
--                   the frame must exist
--   RegisterEvents  so no event arrives before the first layout exists
--   Sorter.RegisterEvents  the events that stop a running sort (003), after the inventory's
--   UI:UpdateMoney  last: the gold amount is correct before the window is first shown (FR-016)
local loginSteps = {
    { "ItemButtons.Init", function() ns.ItemButtons.Init() end },
    { "UI.BuildFrame", function() ns.UI.BuildFrame() end },
    { "Money.Init", function() if ns.Money then ns.Money.Init() end end },
    { "Inventory.ScanAll", function() ns.Inventory.ScanAll() end },
    { "UI:Refresh", function() ns.UI:Refresh() end },
    { "UI.RestorePosition", function() ns.UI.RestorePosition() end },
    { "UI.InstallHooks", function() ns.UI.InstallHooks() end },
    { "BagBar.Install", function() ns.BagBar.Install() end },
    { "Inventory.RegisterEvents", function() ns.Inventory.RegisterEvents() end },
    { "Sorter.RegisterEvents", function() ns.Sorter.RegisterEvents() end },
    { "UI:UpdateMoney", function() if ns.UI and ns.UI.UpdateMoney then ns.UI:UpdateMoney() end end },
}

local function printDebug()
    local version, build, date, interface = GetBuildInfo()
    say(("client %s (build %s, %s), interface %s"):format(
        tostring(version), tostring(build), tostring(date), tostring(interface)))

    local C = ns.Compat
    if C then
        say(("Compat: HasContainerAPI=%s HasInstantInfo=%s HasQuestInfo=%s HasBagFamily=%s"
            .. " HasPickup=%s HasItemFamily=%s"):format(
            tostring(C.HasContainerAPI), tostring(C.HasInstantInfo),
            tostring(C.HasQuestInfo), tostring(C.HasBagFamily),
            tostring(C.HasPickup), tostring(C.HasItemFamily)))
        local keyring = C.KeyringBag()
        say(("keyring bag: %s, slots: %s"):format(
            keyring and tostring(keyring) or "none", keyring and tostring(C.GetNumSlots(keyring)) or "n/a"))
    else
        say("Compat: not loaded")
    end

    local UI = ns.UI
    local missing = UI and UI.missingHooks
    if type(missing) == "table" and #missing > 0 then
        say("hooks missing on this build: " .. table.concat(missing, ", "))
    else
        say("hooks missing on this build: none reported")
    end

    local IB = ns.ItemButtons
    -- Choosing the look needs no bag window, so the lines are there before the bags are first opened.
    local look = IB and IB.Look and ns.SlotLook and IB.Look()
    for _, piece in ipairs({ "background", "border", "quality" }) do
        say("slot " .. piece .. ": " .. (look and ns.SlotLook.Describe(look, piece) or "not loaded"))
    end
    say("skin: " .. (ns.Skin and tostring(ns.Skin.Tier()) or "not loaded"))

    if IB and IB.DiagnosticLine then
        say(IB.DiagnosticLine(IB.SampleButton and IB.SampleButton() or nil))
    end

    local ms = UI and UI.lastRefreshMs
    say("last full refresh: " .. (ms and ("%.2f ms"):format(ms) or "n/a"))
end

local function onSlash(msg)
    local cmd = (msg or ""):match("^%s*(%S*)"):lower()
    if cmd == "debug" then
        printDebug()
    elseif cmd == "" then
        local UI = ns.UI
        if UI and type(UI.Toggle) == "function" then
            UI:Toggle()
        end
    else
        say("/bagger [debug]")
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
-- PLAYER_MONEY only refreshes the money display, never the layout (research R7).
pcall(frame.RegisterEvent, frame, "PLAYER_MONEY")
frame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= addonName then
            return
        end
        BaggerDB = ns.DB.Migrate(BaggerDB)
    elseif event == "PLAYER_MONEY" then
        if ns.UI and ns.UI.UpdateMoney then
            ns.UI:UpdateMoney()
        end
    elseif event == "PLAYER_LOGIN" then
        for i = 1, #loginSteps do
            local step = loginSteps[i]
            local ok, err = pcall(step[2])
            if not ok then
                say(("login step %s failed: %s"):format(step[1], tostring(err)))
            end
        end
    end
end)

SLASH_BAGGER1 = "/bagger"
SlashCmdList.BAGGER = onSlash
