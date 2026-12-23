-- Spec for Core.lua (T025): PLAYER_LOGIN step order, fail-soft steps, /bagger toggle.
-- luacheck: globals SlashCmdList
local load = require("tests.helpers.load").load

local function hasValue(list, value)
    for _, v in ipairs(list) do
        if v == value then return true end
    end
    return false
end

describe("Core login wiring", function()
    local calls, printed, onEvent, ns, registered
    local saved = {}

    local function fake(name)
        return function() calls[#calls + 1] = name end
    end

    before_each(function()
        calls, printed, registered = {}, {}, {}
        for _, g in ipairs({ "CreateFrame", "print", "SlashCmdList", "SLASH_BAGGER1", "BaggerDB" }) do
            saved[g] = _G[g]
        end
        _G.CreateFrame = function()
            local f = {}
            function f.RegisterEvent(_, e) registered[#registered + 1] = e end
            function f.SetScript(_, _, fn) onEvent = fn end
            return f
        end
        _G.print = function(msg) printed[#printed + 1] = msg end
        _G.SlashCmdList = {}
        ns = {
            ItemButtons = { Init = fake("Init") },
            Money = { Init = fake("MoneyInit") },
            Inventory = { ScanAll = fake("ScanAll"), RegisterEvents = fake("RegisterEvents") },
            Sorter = { RegisterEvents = fake("SorterRegisterEvents") },
            BagBar = { Install = fake("BagBarInstall") },
            UI = {
                BuildFrame = fake("BuildFrame"),
                UpdateMoney = function(self)
                    assert.equal(ns.UI, self)
                    calls[#calls + 1] = "UpdateMoney"
                end,
                RestorePosition = fake("RestorePosition"),
                InstallHooks = fake("InstallHooks"),
                Refresh = function(self)
                    assert.equal(ns.UI, self) -- colon call
                    calls[#calls + 1] = "Refresh"
                end,
                Toggle = function(self)
                    assert.equal(ns.UI, self)
                    calls[#calls + 1] = "Toggle"
                end,
            },
        }
        load("Core.lua", ns)
    end)

    after_each(function()
        for g, v in pairs(saved) do
            _G[g] = v
        end
    end)

    it("runs the steps in order", function()
        onEvent(nil, "PLAYER_LOGIN")
        assert.same({ "Init", "BuildFrame", "MoneyInit", "ScanAll", "Refresh",
            "RestorePosition", "InstallHooks", "BagBarInstall", "RegisterEvents",
            "SorterRegisterEvents", "UpdateMoney" }, calls)
        assert.same({}, printed)
    end)

    it("keeps going and reports when a step fails", function()
        ns.UI.BuildFrame = function() error("boom") end
        onEvent(nil, "PLAYER_LOGIN")
        assert.equal(1, #printed)
        assert.truthy(printed[1]:find("UI.BuildFrame", 1, true))
        assert.truthy(printed[1]:find("boom", 1, true))
        assert.equal("UpdateMoney", calls[#calls])
        assert.truthy(hasValue(calls, "RegisterEvents"))
    end)

    it("reports a missing ns.Sorter as one failed step and still finishes", function()
        ns.Sorter = nil
        onEvent(nil, "PLAYER_LOGIN")
        assert.equal(1, #printed)
        assert.truthy(printed[1]:find("Sorter.RegisterEvents", 1, true))
        assert.equal("UpdateMoney", calls[#calls])
    end)

    it("PLAYER_MONEY updates only the money display", function()
        assert.truthy(hasValue(registered, "PLAYER_MONEY"))
        onEvent(nil, "PLAYER_MONEY")
        assert.same({ "UpdateMoney" }, calls)
    end)

    it("does not error when ns.UI or ns.Money is missing", function()
        ns.UI, ns.Money = nil, nil
        assert.has_no.errors(function() onEvent(nil, "PLAYER_MONEY") end)
        onEvent(nil, "PLAYER_LOGIN")
        assert.equal(4, #printed) -- UI steps fail soft; the Money steps are skipped silently
    end)

    it("exports the chat-prefix print as ns.Core.Say", function()
        assert.is_function(ns.Core.Say)
        ns.Core.Say("hello")
        assert.equal(1, #printed)
        assert.truthy(printed[1]:find("Bagger", 1, true))
        assert.truthy(printed[1]:find("hello", 1, true))
    end)

    it("/bagger debug lists HasPickup and HasItemFamily among the Compat flags", function()
        local savedBuild = _G.GetBuildInfo
        _G.GetBuildInfo = function() return "1.60.1", "71427", "Dec 10 2026", 16001 end
        ns.Compat = {
            HasContainerAPI = true, HasInstantInfo = false, HasQuestInfo = true, HasBagFamily = true,
            HasPickup = true, HasItemFamily = false,
            KeyringBag = function() return nil end,
        }
        SlashCmdList.BAGGER("debug")
        _G.GetBuildInfo = savedBuild
        local line
        for _, msg in ipairs(printed) do
            if msg:find("Compat:", 1, true) then line = msg end
        end
        assert.truthy(line)
        assert.truthy(line:find("HasPickup=true", 1, true))
        assert.truthy(line:find("HasItemFamily=false", 1, true))
        assert.truthy(line:find("HasContainerAPI=true", 1, true))
    end)

    it("/bagger debug names the look in use (004)", function()
        local savedBuild = _G.GetBuildInfo
        _G.GetBuildInfo = function() return "1.60.1", "71542", "Dec 16 2026", 16001 end
        for _, tier in ipairs({ "metal", "plain" }) do
            printed = {}
            ns.Skin = { Tier = function() return tier end }
            SlashCmdList.BAGGER("debug")
            local found = false
            for _, msg in ipairs(printed) do
                if msg:find("skin: " .. tier, 1, true) then found = true end
            end
            assert.is_true(found, tier)
        end
        _G.GetBuildInfo = savedBuild
    end)

    it("/bagger debug names the slot look per piece (005)", function()
        local savedBuild = _G.GetBuildInfo
        _G.GetBuildInfo = function() return "1.60.1", "71542", "Dec 16 2026", 16001 end
        load("Logic/SlotLook.lua", ns)
        local art = { kind = "atlas", name = "bags-item-slot64", bordered = true }
        local cases = {
            { { background = art, border = "shared", quality = "plain" },
                { "slot background: client art (bags-item-slot64)",
                    "slot border: client art (part of bags-item-slot64)", "slot quality: plain" } },
            { { background = "plain", border = art, quality = "plain" },
                { "slot background: plain", "slot border: client art (bags-item-slot64)", "slot quality: plain" } },
        }
        for _, case in ipairs(cases) do
            printed = {}
            ns.ItemButtons.Look = function() return case[1] end
            SlashCmdList.BAGGER("debug")
            local text = table.concat(printed, "\n")
            for _, expected in ipairs(case[2]) do
                assert.truthy(text:find(expected, 1, true), expected)
            end
            assert.falsy(text:find("empty slot art", 1, true))
        end
        _G.GetBuildInfo = savedBuild
    end)

    it("/bagger with no argument toggles the window", function()
        SlashCmdList.BAGGER("")
        assert.same({ "Toggle" }, calls)
    end)
end)
