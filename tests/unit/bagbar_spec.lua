-- Spec for UI/BagBar.lua (007): which bag bar buttons get hooks and which bag is told to glow,
-- from a hover or from where the mouse is when the window opens.
-- 008: which buttons get the emptying click, and when a click starts an emptying.
local load = require("tests.helpers.load").load

local BACKPACK, BAG1, BAG2 = "MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot"
local REAGENT, KEYRING = "CharacterReagentBag0Slot", "KeyRingButton"
local GLOBALS = {
    BACKPACK, BAG1, BAG2, "CharacterBag2Slot", "CharacterBag3Slot", REAGENT,
    KEYRING, "NUM_BAG_SLOTS", "NUM_REAGENTBAG_SLOTS",
}

-- A frame that records its HookScript handlers; `fail` names a script HookScript errors on.
local function mockFrame(fail)
    local f = { hooks = {}, setScripts = 0, over = false, visible = true, asked = 0 }
    function f.HookScript(self, script, fn)
        if script == fail then error("cannot hook " .. script) end
        local list = self.hooks[script] or {}
        self.hooks[script] = list
        list[#list + 1] = fn
    end
    function f.SetScript(self) self.setScripts = self.setScripts + 1 end
    function f.IsMouseOver(self)
        self.asked = self.asked + 1
        return self.over
    end
    function f.IsVisible(self) return self.visible end
    function f.IsShown(self) return self.shown end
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
    local ns, window, glows, saved, keyBag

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
        keyBag = -1
        ns = load("Logic/BagHover.lua", {
            ItemButtons = {
                SetGlowBag = function(bag)
                    glows.n = glows.n + 1
                    glows[glows.n] = bag
                end,
            },
            Compat = { KeyringBag = function() return keyBag end },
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
        assert.equal(4, _G[BAG1]:hookCount())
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

    it("glows the reagent bag from its own button", function()
        buttons(REAGENT)
        ns.BagBar.Install()
        window:fire("OnShow")
        _G[REAGENT]:fire("OnEnter")
        assert.equal(5, last())
        _G[REAGENT]:fire("OnLeave")
        assert.is_nil(last())
    end)

    it("leaves the reagent button alone without reagent slots", function()
        _G.NUM_REAGENTBAG_SLOTS = nil
        buttons(BACKPACK, REAGENT)
        ns.BagBar.Install()
        assert.same({ BACKPACK }, foundNames())
        assert.equal(0, _G[REAGENT]:hookCount())
    end)

    it("asks for the keyring bag at hover time", function()
        buttons(KEYRING)
        keyBag = nil
        ns.BagBar.Install()
        window:fire("OnShow")
        keyBag = -1
        _G[KEYRING]:fire("OnEnter")
        assert.equal(-1, last())
        _G[KEYRING]:fire("OnLeave")
        assert.is_nil(last())
        keyBag = -2
        _G[KEYRING]:fire("OnEnter")
        assert.equal(-2, last())
    end)

    it("glows nothing from the keyring button without a keyring bag", function()
        buttons(BACKPACK, KEYRING)
        ns.BagBar.Install()
        window:fire("OnShow")
        _G[BACKPACK]:fire("OnEnter")
        keyBag = nil
        local calls = glows.n
        _G[KEYRING]:fire("OnEnter")
        assert.equal(calls + 1, glows.n)
        assert.is_nil(last())
    end)

    it("works for the other sources without a keyring button", function()
        buttons(BACKPACK, BAG1, REAGENT)
        ns.BagBar.Install()
        assert.same({ BACKPACK, BAG1, REAGENT }, foundNames())
        window:fire("OnShow")
        for name, bag in pairs({ [BACKPACK] = 0, [BAG1] = 1, [REAGENT] = 5 }) do
            _G[name]:fire("OnEnter")
            assert.equal(bag, last())
        end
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

    -- Installs with the given buttons; the mouse is on those named in `over`.
    local function installUnder(names, ...)
        buttons(unpack(names))
        ns.BagBar.Install()
        for _, name in ipairs({ ... }) do
            _G[name].over = true
        end
    end

    local function fail()
        error("no answer")
    end

    it("glows the bag under the mouse as the window opens", function()
        installUnder({ BACKPACK, BAG1, BAG2 }, BAG2)
        window:fire("OnShow")
        assert.equal(2, last())
        assert.equal(1, glows.n)
        _G[BAG2]:fire("OnLeave")
        assert.is_nil(last())
    end)

    it("takes the first source in bar order under the mouse", function()
        installUnder({ BACKPACK, BAG1, BAG2 }, BAG1, BAG2)
        window:fire("OnShow")
        assert.equal(1, last())
    end)

    it("ignores a hidden source under the mouse", function()
        installUnder({ BAG1, BAG2 }, BAG1, BAG2)
        _G[BAG1].visible = false
        window:fire("OnShow")
        assert.equal(2, last())
        window:fire("OnHide")
        _G[BAG2].visible = false
        window:fire("OnShow")
        assert.is_nil(last())
    end)

    it("glows nothing when no source is under the mouse", function()
        installUnder({ BACKPACK, BAG1 })
        window:fire("OnShow")
        assert.equal(1, glows.n)
        assert.is_nil(last())
    end)

    for _, method in ipairs({ "IsMouseOver", "IsVisible" }) do
        it("treats a button's " .. method .. " that errors as false", function()
            installUnder({ BAG1, BAG2 }, BAG1, BAG2)
            _G[BAG1][method] = fail
            assert.has_no.errors(function() window:fire("OnShow") end)
            assert.equal(2, last())
        end)
    end

    it("glows nothing and asks no button when the window is under the mouse", function()
        installUnder({ BACKPACK, BAG1 }, BAG1)
        window.over = true
        window:fire("OnShow")
        assert.is_nil(last())
        assert.equal(0, _G[BACKPACK].asked)
        assert.equal(0, _G[BAG1].asked)
    end)

    it("scans when the window's IsMouseOver errors", function()
        installUnder({ BAG1 }, BAG1)
        window.IsMouseOver = fail
        assert.has_no.errors(function() window:fire("OnShow") end)
        assert.equal(1, last())
    end)

    it("scans when the window has no IsMouseOver", function()
        installUnder({ BAG1 }, BAG1)
        window.IsMouseOver = nil
        assert.has_no.errors(function() window:fire("OnShow") end)
        assert.equal(1, last())
    end)

    it("does not keep the glow over a close and a reopen away from the bar", function()
        installUnder({ BAG1 })
        window:fire("OnShow")
        _G[BAG1]:fire("OnEnter")
        assert.equal(1, last())
        window:fire("OnHide")
        window:fire("OnShow")
        assert.is_nil(last())
    end)

    it("glows the bag under a resting mouse when B opens the window", function()
        installUnder({ BAG1 }, BAG1)
        -- No OnEnter at all: the mouse was there before the hooks, as after /reload.
        window:fire("OnShow")
        assert.equal(1, last())
    end)

    it("glows the backpack when a click on it opens the window", function()
        installUnder({ BACKPACK }, BACKPACK)
        _G[BACKPACK]:fire("OnEnter")
        assert.is_nil(last())
        window:fire("OnShow")
        assert.equal(0, last())
    end)

    describe("Shift+right-click (008)", function()
        local FIVE = {
            [BAG1] = 1, [BAG2] = 2, CharacterBag2Slot = 3, CharacterBag3Slot = 4, [REAGENT] = 5,
        }
        local calls, onlyShift

        before_each(function()
            calls, onlyShift = {}, true
            ns.Compat.OnlyShiftDown = function() return onlyShift end
            ns.UI.HoldWindow = function() calls[#calls + 1] = "hold" end
            ns.Sorter = { Empty = function(bag) calls[#calls + 1] = bag end }
            window.shown = true
        end)

        -- Runs the button's PreClick hooks as the client does, with the mouse button.
        local function click(name, mouseButton)
            for _, fn in ipairs(_G[name].hooks.PreClick or {}) do
                fn(_G[name], mouseButton, false)
            end
        end

        local function install(...)
            buttons(...)
            ns.BagBar.Install()
        end

        it("hooks PreClick on the five bag buttons only", function()
            install(unpack(GLOBALS, 1, 7))
            ns.BagBar.Install()
            for name in pairs(FIVE) do
                assert.equal(1, #_G[name].hooks.PreClick)
                assert.equal(4, _G[name]:hookCount())
            end
            for _, name in ipairs({ BACKPACK, KEYRING }) do
                assert.is_nil(_G[name].hooks.PreClick)
                assert.equal(3, _G[name]:hookCount())
            end
        end)

        it("holds the window, then empties the clicked button's bag", function()
            install(unpack(GLOBALS, 1, 7))
            for name, bag in pairs(FIVE) do
                calls = {}
                click(name, "RightButton")
                assert.same({ "hold", bag }, calls)
            end
        end)

        it("does nothing for another mouse button", function()
            install(BAG1)
            for _, mouseButton in ipairs({ "LeftButton", "MiddleButton", "Button4", "Button5" }) do
                click(BAG1, mouseButton)
            end
            click(BAG1, nil)
            assert.same({}, calls)
        end)

        it("does nothing unless Shift is the only modifier", function()
            install(BAG1)
            onlyShift = false
            click(BAG1, "RightButton")
            assert.same({}, calls)
        end)

        it("does nothing with the window closed", function()
            install(BAG1)
            window.shown = false
            click(BAG1, "RightButton")
            assert.same({}, calls)
        end)

        it("asks about the window at click time", function()
            window.shown = false
            install(BAG1)
            window.shown = true
            click(BAG1, "RightButton")
            assert.same({ "hold", 1 }, calls)
        end)

        it("keeps the hover and the source when the PreClick hook errors", function()
            _G[BAG1] = mockFrame("PreClick")
            assert.has_no.errors(function() install(BAG2) end)
            assert.same({ BAG1, BAG2 }, foundNames())
            assert.equal(3, _G[BAG1]:hookCount())
            window:fire("OnShow")
            _G[BAG1]:fire("OnEnter")
            assert.equal(1, last())
            _G[BAG1]:fire("OnLeave")
            assert.is_nil(last())
            click(BAG2, "RightButton")
            assert.same({ "hold", 2 }, calls)
        end)

        it("adds no click to a button whose hover hooks failed", function()
            _G[BAG1] = mockFrame("OnEnter")
            install()
            assert.is_nil(_G[BAG1].hooks.PreClick)
        end)

        it("changes nothing on the button but its hooks", function()
            buttons(BAG1)
            local changed = 0
            _G[BAG1].RegisterForClicks = function() changed = changed + 1 end
            ns.BagBar.Install()
            click(BAG1, "RightButton")
            assert.equal(0, changed)
            assert.equal(0, _G[BAG1].setScripts)
        end)
    end)
end)
