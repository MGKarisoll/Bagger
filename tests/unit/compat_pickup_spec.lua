-- Compat additions for the sort button (003, contracts/sort.md § ns.Compat): PickupItem, cursor
-- helpers, HasAtlas and the new slot facts (maxStack, itemFamily, quality fallback).
local load = require("tests.helpers.load")

local GLOBALS = { "C_Container", "C_Item", "C_Texture", "PickupContainerItem", "CursorHasItem",
    "GetCursorInfo", "ClearCursor", "GetItemFamily", "GetItemInfo", "GetItemInfoInstant" }

describe("Compat for sorting", function()
    local Compat

    before_each(function()
        for _, g in ipairs(GLOBALS) do
            _G[g] = nil
        end
        Compat = load.load("Compat.lua", {}).Compat
    end)

    after_each(function()
        for _, g in ipairs(GLOBALS) do
            _G[g] = nil
        end
    end)

    describe("PickupItem", function()
        it("prefers C_Container.PickupContainerItem", function()
            local calls = {}
            _G.C_Container = { PickupContainerItem = function(b, s) calls[#calls + 1] = { "c", b, s } end }
            _G.PickupContainerItem = function(b, s) calls[#calls + 1] = { "g", b, s } end
            Compat.PickupItem(2, 7)
            assert.same({ { "c", 2, 7 } }, calls)
            assert.is_true(Compat.HasPickup)
        end)

        it("falls back to the global", function()
            local calls = {}
            _G.C_Container = {}
            _G.PickupContainerItem = function(b, s) calls[#calls + 1] = { "g", b, s } end
            Compat.PickupItem(0, 1)
            assert.same({ { "g", 0, 1 } }, calls)
            assert.is_true(Compat.HasPickup)
        end)

        it("is nil without both, and is resolved at call time", function()
            assert.is_nil(Compat.PickupItem)
            assert.is_false(Compat.HasPickup)
            _G.PickupContainerItem = function() end
            assert.is_function(Compat.PickupItem)
        end)
    end)

    describe("CursorBusy", function()
        it("uses CursorHasItem when it exists", function()
            local has = true
            _G.CursorHasItem = function() return has end
            _G.GetCursorInfo = function() error("must not be called") end
            assert.is_true(Compat.CursorBusy())
            has = false
            assert.is_false(Compat.CursorBusy())
            has = nil
            assert.is_false(Compat.CursorBusy())
        end)

        it("else uses GetCursorInfo() ~= nil (no value at all means empty)", function()
            _G.GetCursorInfo = function() return "item", 6948 end
            assert.is_true(Compat.CursorBusy())
            _G.GetCursorInfo = function() end
            assert.is_false(Compat.CursorBusy())
        end)

        it("is false without both", function()
            assert.is_false(Compat.CursorBusy())
        end)
    end)

    describe("ClearCursor", function()
        it("calls the global", function()
            local n = 0
            _G.ClearCursor = function() n = n + 1 end
            Compat.ClearCursor()
            assert.equal(1, n)
        end)

        it("is nil-safe without it", function()
            assert.has_no.errors(function() Compat.ClearCursor() end)
        end)
    end)

    describe("HasAtlas", function()
        it("is false without C_Texture or without GetAtlasInfo", function()
            assert.is_false(Compat.HasAtlas("bags-button-autosort-up"))
            _G.C_Texture = {}
            assert.is_false(Compat.HasAtlas("bags-button-autosort-up"))
        end)

        it("is false for an unknown name and true for a known one", function()
            _G.C_Texture = {
                GetAtlasInfo = function(name)
                    if name == "bags-button-autosort-up" then return { width = 28 } end
                    return nil
                end,
            }
            assert.is_true(Compat.HasAtlas("bags-button-autosort-up"))
            assert.is_false(Compat.HasAtlas("no-such-atlas"))
        end)

        it("never errors", function()
            _G.C_Texture = { GetAtlasInfo = function() error("boom") end }
            assert.has_no.errors(function()
                assert.is_false(Compat.HasAtlas("x"))
                assert.is_false(Compat.HasAtlas(nil))
            end)
        end)
    end)

    describe("HasItemFamily", function()
        it("is true when either form exists", function()
            assert.is_false(Compat.HasItemFamily)
            _G.GetItemFamily = function() end
            assert.is_true(Compat.HasItemFamily)
            _G.GetItemFamily = nil
            _G.C_Item = { GetItemFamily = function() end }
            assert.is_true(Compat.HasItemFamily)
            _G.C_Item = {}
            assert.is_false(Compat.HasItemFamily)
        end)
    end)

    describe("GetSlotFacts", function()
        local infoCalls, info

        -- GetItemInfo returns: 3 = quality, 8 = maxStack, 12 = classID, 13 = subclassID.
        local function itemInfo(quality, maxStack, classID, subclassID)
            return { "name", "link", quality, 1, 1, "type", "subtype", maxStack, "loc", 1, 1, classID, subclassID }
        end

        before_each(function()
            infoCalls = 0
            info = itemInfo(1, 20, 7, 5)
            _G.C_Container = {
                GetContainerItemInfo = function(_, slot)
                    if slot == 1 then
                        return { iconFileID = 1, stackCount = 3, isLocked = false, quality = 2,
                            hyperlink = "|Hitem:100::|h[x]|h", itemID = 100 }
                    elseif slot == 2 then
                        return { iconFileID = 1, stackCount = 1, isLocked = false, quality = nil,
                            hyperlink = "|Hitem:100::|h[x]|h", itemID = 100 }
                    elseif slot == 3 then
                        return { iconFileID = 1, stackCount = 1, isLocked = false, quality = -1,
                            hyperlink = "|Hitem:100::|h[x]|h", itemID = 100 }
                    end
                    return nil
                end,
            }
            _G.GetItemInfo = function()
                infoCalls = infoCalls + 1
                if info == nil then return nil end
                return unpack(info, 1, 13)
            end
        end)

        it("returns maxStack from the 8th return of GetItemInfo", function()
            assert.equal(20, Compat.GetSlotFacts(0, 1).maxStack)
        end)

        it("maxStack is nil while the item is not loaded", function()
            info = nil
            local facts = Compat.GetSlotFacts(0, 1)
            assert.is_nil(facts.maxStack)
            assert.is_nil(facts.classID)
            assert.equal(100, facts.itemID)
        end)

        it("keeps the container quality when it is a number >= 0", function()
            assert.equal(2, Compat.GetSlotFacts(0, 1).quality)
            info = itemInfo(4, 20, 7, 5)
            assert.equal(2, Compat.GetSlotFacts(0, 1).quality)
        end)

        it("takes quality from GetItemInfo when the container API gives none or a negative one", function()
            info = itemInfo(3, 20, 7, 5)
            assert.equal(3, Compat.GetSlotFacts(0, 2).quality)
            assert.equal(3, Compat.GetSlotFacts(0, 3).quality)
            info = nil
            assert.is_nil(Compat.GetSlotFacts(0, 2).quality)
            assert.is_nil(Compat.GetSlotFacts(0, 3).quality)
        end)

        it("still reads classID and subclassID", function()
            local facts = Compat.GetSlotFacts(0, 1)
            assert.equal(7, facts.classID)
            assert.equal(5, facts.subclassID)
        end)

        it("calls GetItemInfo once per occupied slot and not for an empty one", function()
            Compat.GetSlotFacts(0, 1)
            assert.equal(1, infoCalls)
            Compat.GetSlotFacts(0, 2)
            assert.equal(2, infoCalls)
            assert.is_nil(Compat.GetSlotFacts(0, 9))
            assert.equal(2, infoCalls)
        end)

        it("calls GetItemInfo once also when GetItemInfoInstant gives the class", function()
            _G.GetItemInfoInstant = function() return 100, "t", "st", "loc", 1, 2, 8 end
            local facts = Compat.GetSlotFacts(0, 1)
            assert.equal(1, infoCalls)
            assert.equal(2, facts.classID)
            assert.equal(8, facts.subclassID)
            assert.equal(20, facts.maxStack)
        end)

        it("is nil-safe without GetItemInfo", function()
            _G.GetItemInfo = nil
            local facts = Compat.GetSlotFacts(0, 2)
            assert.is_nil(facts.maxStack)
            assert.is_nil(facts.quality)
        end)

        describe("isReagent", function()
            -- 17th return of GetItemInfo (gate G5: `false` for the Hearthstone on this client).
            local function withFlag(flag)
                _G.GetItemInfo = function()
                    return "name", "link", 1, 1, 1, "type", "subtype", 20, "loc", 1, 1, 7, 5, 1, 0, nil, flag
                end
            end

            it("is true when the 17th return of GetItemInfo is true", function()
                withFlag(true)
                assert.is_true(Compat.GetSlotFacts(0, 1).isReagent)
            end)

            it("is false for false, nil and any other value", function()
                withFlag(false)
                assert.is_false(Compat.GetSlotFacts(0, 1).isReagent)
                withFlag(nil)
                assert.is_false(Compat.GetSlotFacts(0, 1).isReagent)
                withFlag(1)
                assert.is_false(Compat.GetSlotFacts(0, 1).isReagent)
            end)

            it("is false while the item is not loaded and without GetItemInfo", function()
                info = nil
                assert.is_false(Compat.GetSlotFacts(0, 1).isReagent)
                _G.GetItemInfo = nil
                assert.is_false(Compat.GetSlotFacts(0, 1).isReagent)
            end)

            it("does not add a GetItemInfo call", function()
                Compat.GetSlotFacts(0, 1)
                assert.equal(1, infoCalls)
            end)
        end)

        describe("itemFamily", function()
            it("comes from C_Item.GetItemFamily when it exists", function()
                _G.C_Item = { GetItemFamily = function() return 4 end }
                _G.GetItemFamily = function() return 1 end
                assert.equal(4, Compat.GetSlotFacts(0, 1).itemFamily)
            end)

            it("falls back to the global GetItemFamily", function()
                _G.C_Item = {}
                _G.GetItemFamily = function() return 1 end
                assert.equal(1, Compat.GetSlotFacts(0, 1).itemFamily)
            end)

            it("is nil without both", function()
                assert.is_nil(Compat.GetSlotFacts(0, 1).itemFamily)
            end)

            it("is nil when the call returns nil (item not loaded)", function()
                _G.C_Item = { GetItemFamily = function() return nil end }
                assert.is_nil(Compat.GetSlotFacts(0, 1).itemFamily)
            end)

            it("keeps 0 (fits no specialty bag)", function()
                _G.C_Item = { GetItemFamily = function() return 0 end }
                assert.equal(0, Compat.GetSlotFacts(0, 1).itemFamily)
            end)

            it("is asked with the item ID or link", function()
                local arg
                _G.C_Item = { GetItemFamily = function(a) arg = a return 2 end }
                Compat.GetSlotFacts(0, 1)
                assert.truthy(arg == 100 or arg == "|Hitem:100::|h[x]|h")
            end)
        end)
    end)
end)
