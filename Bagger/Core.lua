-- Core: the single event frame, SavedVariables migration, login step list and /bagger.
-- See specs/001-combined-bag-categories/contracts/modules.md § Slash command.
local addonName, ns = ...

local Core = {}
ns.Core = Core

-- Ordered login steps (run on PLAYER_LOGIN). Each entry is a function(). T025 fills this list.
local loginSteps = {}

local function say(msg)
    print("|cff66ccffBagger|r " .. tostring(msg))
end

local function printDebug()
    local version, build, date, interface = GetBuildInfo()
    say(("client %s (build %s, %s), interface %s"):format(
        tostring(version), tostring(build), tostring(date), tostring(interface)))

    local C = ns.Compat
    if C then
        say(("Compat: HasContainerAPI=%s HasInstantInfo=%s HasQuestInfo=%s HasBagFamily=%s"):format(
            tostring(C.HasContainerAPI), tostring(C.HasInstantInfo),
            tostring(C.HasQuestInfo), tostring(C.HasBagFamily)))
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
frame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= addonName then
            return
        end
        BaggerDB = ns.DB.Migrate(BaggerDB)
    elseif event == "PLAYER_LOGIN" then
        for i = 1, #loginSteps do
            loginSteps[i]()
        end
    end
end)

SLASH_BAGGER1 = "/bagger"
SlashCmdList.BAGGER = onSlash
