-- Compat additions for the window skin (004, contracts/ui-skin.md § ns.Compat): HasNineSlice,
-- ApplyNineSlice and SetPortrait, with stubs for the game names.
local load = require("tests.helpers.load").load

local GLOBALS = { "NineSliceUtil", "NineSliceLayouts", "SetPortraitToTexture" }
local ICON = "Interface\\Icons\\INV_Misc_Bag_08"

describe("Compat for the skin", function()
    local Compat

    before_each(function()
        for _, g in ipairs(GLOBALS) do
            _G[g] = nil
        end
        Compat = load("Compat.lua", {}).Compat
    end)

    after_each(function()
        for _, g in ipairs(GLOBALS) do
            _G[g] = nil
        end
    end)

    describe("HasNineSlice", function()
        it("is false without NineSliceUtil", function()
            _G.NineSliceLayouts = { Portrait = {} }
            assert.is_false(Compat.HasNineSlice("Portrait"))
        end)

        it("is false without ApplyLayoutByName", function()
            _G.NineSliceUtil = { GetLayout = function() return {} end }
            assert.is_false(Compat.HasNineSlice("Portrait"))
        end)

        it("asks NineSliceUtil.GetLayout when it exists", function()
            _G.NineSliceUtil = {
                ApplyLayoutByName = function() end,
                GetLayout = function(name) return name == "Portrait" and {} or nil end,
            }
            assert.is_true(Compat.HasNineSlice("Portrait"))
            assert.is_false(Compat.HasNineSlice("Unknown"))
        end)

        it("else looks in NineSliceLayouts", function()
            _G.NineSliceUtil = { ApplyLayoutByName = function() end }
            assert.is_false(Compat.HasNineSlice("Portrait"))
            _G.NineSliceLayouts = { Portrait = {} }
            assert.is_true(Compat.HasNineSlice("Portrait"))
            assert.is_false(Compat.HasNineSlice("Unknown"))
        end)

        it("never errors", function()
            _G.NineSliceUtil = {
                ApplyLayoutByName = function() end,
                GetLayout = function() error("boom") end,
            }
            assert.is_false(Compat.HasNineSlice("Portrait"))
            assert.is_false(Compat.HasNineSlice(nil))
            _G.NineSliceUtil = { ApplyLayoutByName = function() end }
            _G.NineSliceLayouts = { Portrait = {} }
            assert.is_false(Compat.HasNineSlice(nil))
            _G.NineSliceUtil = "not a table"
            assert.is_false(Compat.HasNineSlice("Portrait"))
        end)
    end)

    describe("ApplyNineSlice", function()
        it("passes the frame and the layout name on and returns true", function()
            local got
            _G.NineSliceUtil = { ApplyLayoutByName = function(...) got = { ... } end }
            local frame = {}
            assert.is_true(Compat.ApplyNineSlice(frame, "Portrait"))
            assert.equal(frame, got[1])
            assert.equal("Portrait", got[2])
        end)

        it("returns false when the helper is missing", function()
            assert.is_false(Compat.ApplyNineSlice({}, "Portrait"))
            _G.NineSliceUtil = {}
            assert.is_false(Compat.ApplyNineSlice({}, "Portrait"))
        end)

        it("returns false when the helper raises an error", function()
            _G.NineSliceUtil = { ApplyLayoutByName = function() error("boom") end }
            assert.is_false(Compat.ApplyNineSlice({}, "Portrait"))
        end)
    end)

    describe("SetPortrait", function()
        local function newTexture(parent)
            local t = { masks = {} }
            function t.SetTexture(_, path) t.path = path end
            function t.GetParent() return parent end
            function t.AddMaskTexture(_, mask) t.masks[#t.masks + 1] = mask end
            return t
        end

        local function maskParent()
            local parent = { created = {} }
            function parent.CreateMaskTexture()
                local mask = {}
                function mask.SetAllPoints(_, region) mask.region = region end
                function mask.SetTexture(_, path) mask.path = path end
                parent.created[#parent.created + 1] = mask
                return mask
            end
            return parent
        end

        it("uses SetPortraitToTexture when it exists", function()
            local got
            _G.SetPortraitToTexture = function(...) got = { ... } end
            local parent = maskParent()
            local texture = newTexture(parent)
            assert.equal("portrait", Compat.SetPortrait(texture, ICON))
            assert.equal(texture, got[1])
            assert.equal(ICON, got[2])
            assert.equal(0, #parent.created)
        end)

        it("else masks the plain texture", function()
            local parent = maskParent()
            local texture = newTexture(parent)
            assert.equal("mask", Compat.SetPortrait(texture, ICON))
            assert.equal(ICON, texture.path)
            assert.equal(1, #parent.created)
            assert.equal(texture, parent.created[1].region)
            assert.equal(130924, parent.created[1].path) -- the game's own portrait mask (gate G3)
            assert.same({ parent.created[1] }, texture.masks)
        end)

        it("else shows the square icon", function()
            local texture = newTexture({})
            assert.equal("square", Compat.SetPortrait(texture, ICON))
            assert.equal(ICON, texture.path)
            assert.equal(0, #texture.masks)
        end)

        it("falls through when a method raises an error", function()
            _G.SetPortraitToTexture = function() error("boom") end
            local texture = newTexture(maskParent())
            assert.equal("mask", Compat.SetPortrait(texture, ICON))

            texture = newTexture({ CreateMaskTexture = function() error("boom") end })
            assert.equal("square", Compat.SetPortrait(texture, ICON))
            assert.equal(ICON, texture.path)
        end)
    end)

    describe("MaskRound", function()
        it("masks any texture and returns true", function()
            local mask = {}
            function mask.SetAllPoints(_, region) mask.region = region end
            function mask.SetTexture(_, file) mask.file = file end
            local texture = {}
            function texture.GetParent() return { CreateMaskTexture = function() return mask end } end
            function texture.AddMaskTexture(_, m) texture.mask = m end
            assert.is_true(Compat.MaskRound(texture))
            assert.equal(texture, mask.region)
            assert.equal(130924, mask.file)
            assert.equal(mask, texture.mask)
        end)

        it("returns false when the client cannot mask", function()
            assert.is_false(Compat.MaskRound({ GetParent = function() return {} end }))
        end)
    end)

    it("resolves the names at call time", function()
        assert.is_false(Compat.HasNineSlice("Portrait"))
        _G.NineSliceUtil = { ApplyLayoutByName = function() end }
        _G.NineSliceLayouts = { Portrait = {} }
        assert.is_true(Compat.HasNineSlice("Portrait"))
        assert.is_true(Compat.ApplyNineSlice({}, "Portrait"))
    end)
end)
