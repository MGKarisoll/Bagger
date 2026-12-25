-- Compat additions for emptying a bag (008, contracts/empty-bag.md § ns.Compat, research R1, R9):
-- OnlyShiftDown and SpellWaiting.
local load = require("tests.helpers.load")

local MODIFIERS = { "IsControlKeyDown", "IsAltKeyDown", "IsMetaKeyDown" }
local GLOBALS = { "IsShiftKeyDown", "IsControlKeyDown", "IsAltKeyDown", "IsMetaKeyDown",
    "SpellIsTargeting", "SpellCanTargetItem" }

describe("Compat for the emptying click", function()
    local Compat

    local function yes() return true end
    local function no() return false end

    before_each(function()
        for _, g in ipairs(GLOBALS) do
            _G[g] = nil
        end
        -- Loaded without the client functions: they must be looked up when asked, not at load.
        Compat = load.load("Compat.lua", {}).Compat
    end)

    after_each(function()
        for _, g in ipairs(GLOBALS) do
            _G[g] = nil
        end
    end)

    describe("OnlyShiftDown", function()
        local function allUp()
            _G.IsShiftKeyDown = yes
            for _, name in ipairs(MODIFIERS) do
                _G[name] = no
            end
        end

        it("is true with Shift down and no other modifier", function()
            allUp()
            assert.is_true(Compat.OnlyShiftDown())
        end)

        it("is false without Shift", function()
            allUp()
            _G.IsShiftKeyDown = no
            assert.is_false(Compat.OnlyShiftDown())
            _G.IsShiftKeyDown = function() end
            assert.is_false(Compat.OnlyShiftDown())
        end)

        for _, name in ipairs(MODIFIERS) do
            it("is false when " .. name .. " is true", function()
                allUp()
                _G[name] = yes
                assert.is_false(Compat.OnlyShiftDown())
            end)

            it("counts a missing " .. name .. " as not down", function()
                allUp()
                _G[name] = nil
                assert.is_true(Compat.OnlyShiftDown())
            end)
        end

        it("counts all three other functions missing as not down", function()
            _G.IsShiftKeyDown = yes
            assert.is_true(Compat.OnlyShiftDown())
        end)

        it("is false without IsShiftKeyDown", function()
            assert.is_false(Compat.OnlyShiftDown())
            for _, name in ipairs(MODIFIERS) do
                _G[name] = no
            end
            assert.is_false(Compat.OnlyShiftDown())
        end)

        it("gives a real boolean for 1 and nil answers", function()
            _G.IsShiftKeyDown = function() return 1 end
            _G.IsControlKeyDown = function() return nil end
            assert.are.equal(true, Compat.OnlyShiftDown())
            _G.IsControlKeyDown = function() return 1 end
            assert.are.equal(false, Compat.OnlyShiftDown())
        end)
    end)

    describe("SpellWaiting", function()
        for _, name in ipairs({ "SpellIsTargeting", "SpellCanTargetItem" }) do
            it("answers with " .. name .. " when it is the only one", function()
                _G[name] = yes
                assert.are.equal(true, Compat.SpellWaiting())
                _G[name] = function() return 1 end
                assert.are.equal(true, Compat.SpellWaiting())
                _G[name] = no
                assert.are.equal(false, Compat.SpellWaiting())
            end)

            it("takes nil or no value from " .. name .. " for false, not for cannot tell", function()
                _G[name] = function() return nil end
                assert.are.equal(false, Compat.SpellWaiting())
                _G[name] = function() end
                assert.are.equal(false, Compat.SpellWaiting())
            end)
        end

        it("asks SpellIsTargeting when both exist, whatever it answers", function()
            _G.SpellCanTargetItem = function() error("must not be called") end
            _G.SpellIsTargeting = yes
            assert.are.equal(true, Compat.SpellWaiting())
            _G.SpellIsTargeting = function() end
            assert.are.equal(false, Compat.SpellWaiting())
        end)

        it("is nil without both", function()
            assert.is_nil(Compat.SpellWaiting())
        end)
    end)
end)
