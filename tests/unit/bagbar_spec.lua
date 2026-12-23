-- Spec for UI/BagBar.lua (007): which bag bar buttons get hooks and which bag is told to glow.
local load = require("tests.helpers.load").load

local BACKPACK, BAG1, BAG2 = "MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot"
local GLOBALS = {
    BACKPACK, BAG1, BAG2, "CharacterBag2Slot", "CharacterBag3Slot", "CharacterReagentBag0Slot",
    "KeyRingButton", "NUM_BAG_SLOTS", "NUM_REAGENTBAG_SLOTS",
}

-- A frame that records its HookScript handlers; `fail` names a script HookScript errors on.
local function mockFrame(fail)
    local f = { hooks = {}, setScripts = 0 }
    function f.HookScript(self, script, fn)
        if script == fail then error("cannot hook " .. script) end
        local list = self.hooks[script] or {}
        self.hooks[script] = list
        list[#list + 1] = fn
    end
    function f.SetScript(self) self.setScripts = self.setScripts + 1 end
    function f.IsMouseOver() return false end
    function f.fire(self, script)
        for _, fn in ipairs(self.hooks[script] or {}) do fn(self) end
    end
    function f.hookCount(self)
        local n = 0
        for _, list in pairs(self.hooks) do n = n + #list end
        return n
    end
    return f
end

describe("BagBar.Install", function()
    local ns, window, glows, saved

    -- The last bag passed to SetGlowBag, and how many calls there were.
    local function last()
        return glows[glows.n]
    end

    before_each(function()
        saved = {}
        for _, g in ipairs(GLOBALS) do
            saved[g] = _G[g]
            _G[g] = nil
        end
        _G.NUM_BAG_SLOTS, _G.NUM_REAGENTBAG_SLOTS = 4, 1
        glows = { n = 0 }
        window = mockFrame()
        ns = load("Logic/BagHover.lua", {
            ItemButtons = {
                SetGlowBag = function(bag)
                    glows.n = glows.n + 1
                    glows[glows.n] = bag
                end,
            },
            Compat = { KeyringBag = function() return -1 end },
            UI = { BuildFrame = function() return window end },
        })
        load("UI/BagBar.lua", ns)
    end)

    after_each(function()
        for _, g in ipairs(GLOBALS) do
            _G[g] = saved[g]
        end
    end)

    local function foundNames()
        local names = {}
        for _, entry in ipairs(ns.BagBar.found) do
            names[#names + 1] = entry.source.name
            assert.equal(_G[entry.source.name], entry.button)
        end
        return names
    end

    local function buttons(...)
        for _, name in ipairs({ ... }) do
            _G[name] = mockFrame()
        end
    end

    it("skips missing and unusable globals", function()
        buttons(BACKPACK)
        _G[BAG1] = "not a frame"
        _G[BAG2] = { IsMouseOver = function() return false end }
        _G.CharacterBag2Slot = { HookScript = function() error("must not be called") end }
        assert.has_no.errors(function() ns.BagBar.Install() end)
        assert.same({ BACKPACK }, foundNames())
    end)

    it("installs without any bag bar button", function()
        assert.has_no.errors(function() ns.BagBar.Install() end)
        assert.same({}, ns.BagBar.found)
        window:fire("OnShow")
        assert.is_nil(last())
    end)

    for _, script in ipairs({ "OnEnter", "OnLeave", "OnHide" }) do
        it("drops only the source whose " .. script .. " hook errors", function()
            buttons(BACKPACK, BAG2)
            _G[BAG1] = mockFrame(script)
            assert.has_no.errors(function() ns.BagBar.Install() end)
            assert.same({ BACKPACK, BAG2 }, foundNames())
            window:fire("OnShow")
            _G[BAG1]:fire("OnEnter")
            assert.is_nil(last())
            _G[BAG2]:fire("OnEnter")
            assert.equal(2, last())
        end)
    end

    it("installs the hooks once", function()
        buttons(BACKPACK, BAG1)
        ns.BagBar.Install()
        ns.BagBar.Install()
        assert.equal(3, _G[BACKPACK]:hookCount())
        assert.equal(3, _G[BAG1]:hookCount())
        assert.equal(2, window:hookCount())
        assert.equal(2, #ns.BagBar.found)
    end)

    it("does not glow while the window is hidden", function()
        buttons(BACKPACK)
        ns.BagBar.Install()
        _G[BACKPACK]:fire("OnEnter")
        assert.is_nil(last())
    end)

    it("glows the hovered bag and moves with the mouse", function()
        buttons(BACKPACK, BAG2)
        ns.BagBar.Install()
        window:fire("OnShow")
        assert.is_nil(last())
        _G[BACKPACK]:fire("OnEnter")
        assert.equal(0, last())
        _G[BAG2]:fire("OnEnter")
        assert.equal(2, last())
        _G[BAG2]:fire("OnLeave")
        assert.is_nil(last())
    end)

    it("keeps the current bag on a late leave of the previous button", function()
        buttons(BACKPACK, BAG2)
        ns.BagBar.Install()
        window:fire("OnShow")
        _G[BACKPACK]:fire("OnEnter")
        _G[BAG2]:fire("OnEnter")
        _G[BACKPACK]:fire("OnLeave")
        assert.equal(2, last())
    end)

    it("treats a hidden source button as left", function()
        buttons(BAG1)
        ns.BagBar.Install()
        window:fire("OnShow")
        _G[BAG1]:fire("OnEnter")
        assert.equal(1, last())
        _G[BAG1]:fire("OnHide")
        assert.is_nil(last())
    end)

    it("clears the glow when the window hides", function()
        buttons(BAG1)
        ns.BagBar.Install()
        window:fire("OnShow")
        _G[BAG1]:fire("OnEnter")
        window:fire("OnHide")
        assert.is_nil(last())
        _G[BAG1]:fire("OnEnter")
        assert.is_nil(last())
    end)

    it("never calls SetScript", function()
        buttons(BACKPACK, BAG1)
        ns.BagBar.Install()
        window:fire("OnShow")
        _G[BAG1]:fire("OnEnter")
        _G[BAG1]:fire("OnLeave")
        window:fire("OnHide")
        assert.equal(0, _G[BACKPACK].setScripts)
        assert.equal(0, _G[BAG1].setScripts)
        assert.equal(0, window.setScripts)
    end)
end)
