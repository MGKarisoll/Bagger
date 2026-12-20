-- Compat additions for the item slots (005, contracts/item-slots.md § ns.Compat): HasArt, SetArt
-- and QualityColorSources, with stubs for the game names.
local load = require("tests.helpers.load").load

local GLOBALS = { "C_Texture", "GetAtlasInfo", "GetFileIDFromPath", "ITEM_QUALITY_COLORS",
    "BAG_ITEM_QUALITY_COLORS" }
local FILE = "Interface\\Buttons\\UI-Quickslot2"

local function atlas(name) return { kind = "atlas", name = name } end
local function file(name) return { kind = "file", name = name } end

local MALFORMED = {
    "not a table", 5, true, {}, { kind = "atlas" }, { name = "x" }, { kind = "sound", name = "x" },
    { kind = "file", name = 5 },
}

describe("Compat for the slot art", function()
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

    describe("HasArt", function()
        it("follows HasAtlas for an atlas", function()
            assert.is_false(Compat.HasArt(atlas("known")))
            _G.C_Texture = { GetAtlasInfo = function(n) return n == "known" and {} or nil end }
            assert.is_true(Compat.HasArt(atlas("known")))
            assert.is_false(Compat.HasArt(atlas("unknown")))
        end)

        it("is true for a file the client has an ID for", function()
            _G.GetFileIDFromPath = function(p) return p == FILE and 130841 or nil end
            assert.is_true(Compat.HasArt(file(FILE)))
            assert.is_false(Compat.HasArt(file("Interface\\Bad\\Nope")))
            _G.GetFileIDFromPath = function() return 0 end
            assert.is_false(Compat.HasArt(file(FILE)))
        end)

        it("is true for a file when the client cannot look it up", function()
            assert.is_true(Compat.HasArt(file(FILE)))
        end)

        it("never errors", function()
            _G.GetFileIDFromPath = function() error("boom") end
            assert.is_false(Compat.HasArt(file(FILE)))
            assert.is_false(Compat.HasArt(nil))
            for _, record in ipairs(MALFORMED) do
                assert.is_false(Compat.HasArt(record))
            end
        end)
    end)

    describe("SetArt", function()
        local function texture()
            local t = {}
            function t.SetAtlas(self, v) self.atlas = v end
            function t.SetTexture(self, v) self.tex = v end
            return t
        end

        it("sets the atlas or the file and returns true", function()
            local a, f = texture(), texture()
            assert.is_true(Compat.SetArt(a, atlas("art")))
            assert.equals("art", a.atlas)
            assert.is_nil(a.tex)
            assert.is_true(Compat.SetArt(f, file(FILE)))
            assert.equals(FILE, f.tex)
        end)

        it("returns false when the call raises or is missing", function()
            local bad = { SetAtlas = function() error("boom") end }
            assert.is_false(Compat.SetArt(bad, atlas("art")))
            assert.is_false(Compat.SetArt(bad, file(FILE)))
            assert.is_false(Compat.SetArt(nil, atlas("art")))
        end)

        it("returns false for a malformed record", function()
            local t = texture()
            assert.is_false(Compat.SetArt(t, nil))
            for _, record in ipairs(MALFORMED) do
                assert.is_false(Compat.SetArt(t, record))
            end
            assert.is_nil(t.atlas)
            assert.is_nil(t.tex)
        end)
    end)

    describe("QualityColorSources", function()
        it("is empty when the client has neither table", function()
            assert.same({}, Compat.QualityColorSources())
            _G.ITEM_QUALITY_COLORS = "not a table"
            assert.same({}, Compat.QualityColorSources())
        end)

        it("returns the client's own tables, the bag colours first", function()
            _G.ITEM_QUALITY_COLORS = { [2] = {} }
            local only = Compat.QualityColorSources()
            assert.equals(1, #only)
            assert.equals(_G.ITEM_QUALITY_COLORS, only[1])
            _G.BAG_ITEM_QUALITY_COLORS = { [2] = {} }
            local both = Compat.QualityColorSources()
            assert.equals(_G.BAG_ITEM_QUALITY_COLORS, both[1])
            assert.equals(_G.ITEM_QUALITY_COLORS, both[2])
        end)
    end)
end)
