-- Spec for Core.lua (T025): PLAYER_LOGIN step order, fail-soft steps, /bagger toggle.
-- luacheck: globals SlashCmdList
local load = require("tests.helpers.load").load

describe("Core login wiring", function()
    local calls, printed, onEvent, ns
    local saved = {}

    local function fake(name)
        return function() calls[#calls + 1] = name end
    end

    before_each(function()
        calls, printed = {}, {}
        for _, g in ipairs({ "CreateFrame", "print", "SlashCmdList", "SLASH_BAGGER1", "BaggerDB" }) do
            saved[g] = _G[g]
        end
        _G.CreateFrame = function()
            local f = {}
            function f.RegisterEvent() end
            function f.SetScript(_, _, fn) onEvent = fn end
            return f
        end
        _G.print = function(msg) printed[#printed + 1] = msg end
        _G.SlashCmdList = {}
        ns = {
            ItemButtons = { Init = fake("Init") },
            Inventory = { ScanAll = fake("ScanAll"), RegisterEvents = fake("RegisterEvents") },
            UI = {
                BuildFrame = fake("BuildFrame"),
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
        assert.same({ "Init", "BuildFrame", "ScanAll", "Refresh", "RestorePosition",
            "InstallHooks", "RegisterEvents" }, calls)
        assert.same({}, printed)
    end)

    it("keeps going and reports when a step fails", function()
        ns.UI.BuildFrame = function() error("boom") end
        onEvent(nil, "PLAYER_LOGIN")
        assert.equal(1, #printed)
        assert.truthy(printed[1]:find("UI.BuildFrame", 1, true))
        assert.truthy(printed[1]:find("boom", 1, true))
        assert.equal("RegisterEvents", calls[#calls])
    end)

    it("/bagger with no argument toggles the window", function()
        SlashCmdList.BAGGER("")
        assert.same({ "Toggle" }, calls)
    end)
end)
