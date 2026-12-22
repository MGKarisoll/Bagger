-- SlotLook (005, contracts/item-slots.md § ns.SlotLook, data-model.md): which art each piece of an
-- item slot uses, and the quality colour.
local load = require("tests.helpers.load").load

local PIECES = { "background", "border", "quality" }

local function atlas(name, extra)
    local record = { kind = "atlas", name = name }
    for k, v in pairs(extra or {}) do
        record[k] = v
    end
    return record
end

-- `exists` that knows the given names and counts how often each record is asked about.
local function existing(...)
    local known, calls = {}, {}
    for _, name in ipairs({ ... }) do
        known[name] = true
    end
    return function(record)
        calls[record] = (calls[record] or 0) + 1
        return known[record.name] == true
    end, calls
end

describe("SlotLook", function()
    local SlotLook, Layout

    before_each(function()
        SlotLook = load("Logic/SlotLook.lua", {}).SlotLook
        Layout = load("Logic/Layout.lua", {}).Layout
    end)

    it("starts quality marks at common, as the client's bags do (gate G2b)", function()
        assert.equals(1, SlotLook.MIN_QUALITY)
        assert.equals("plain", SlotLook.PLAIN)
        assert.equals("shared", SlotLook.SHARED)
    end)

    describe("with its own candidates", function()
        local shipped, bg1, bg2, border1, border2, quality1, quality2

        before_each(function()
            shipped = SlotLook.CANDIDATES
            bg1, bg2 = atlas("bg1", { bordered = true }), atlas("bg2")
            border1, border2 = atlas("border1"), atlas("border2")
            quality1, quality2 = atlas("quality1"), atlas("quality2")
            SlotLook.CANDIDATES = {
                background = { bg1, bg2 },
                border = { border1, border2 },
                quality = { quality1, quality2 },
            }
        end)

        after_each(function() SlotLook.CANDIDATES = shipped end)

        it("takes the first existing candidate of each piece", function()
            local look = SlotLook.Choose(existing("bg2", "border1", "border2", "quality2"))
            assert.equals(bg2, look.background)
            assert.equals(border1, look.border)
            assert.equals(quality2, look.quality)
        end)

        it("is plain when no candidate exists", function()
            local look = SlotLook.Choose(existing())
            for _, piece in ipairs(PIECES) do
                assert.equals(SlotLook.PLAIN, look[piece])
            end
        end)

        it("lets each piece fall back alone", function()
            local look = SlotLook.Choose(existing("border2"))
            assert.equals(SlotLook.PLAIN, look.background)
            assert.equals(border2, look.border)
            assert.equals(SlotLook.PLAIN, look.quality)
        end)

        it("shares the border only with a chosen bordered background", function()
            assert.equals(SlotLook.SHARED, SlotLook.Choose(existing("bg1", "border1")).border)
            assert.equals(SlotLook.SHARED, SlotLook.Choose(existing("bg1")).border)
            assert.equals(border1, SlotLook.Choose(existing("bg2", "border1")).border)
        end)

        it("asks about each record at most once", function()
            for _, names in ipairs({ {}, { "bg1" }, { "bg2", "border2", "quality2" } }) do
                local exists, calls = existing(unpack(names))
                SlotLook.Choose(exists)
                for _, n in pairs(calls) do
                    assert.equals(1, n)
                end
            end
        end)

        it("Drop changes only the failed piece", function()
            for _, piece in ipairs(PIECES) do
                local exists = existing("bg2", "border1", "quality1")
                local look = SlotLook.Choose(exists)
                SlotLook.Drop(look, piece, exists)
                for _, other in ipairs(PIECES) do
                    local expected = ({ background = bg2, border = border1, quality = quality1 })[other]
                    assert.equals(other == piece and SlotLook.PLAIN or expected, look[other])
                end
            end
        end)

        it("Drop chooses a shared border again when its background is dropped", function()
            local exists = existing("bg1", "border2")
            local look = SlotLook.Choose(exists)
            assert.equals(SlotLook.SHARED, look.border)
            SlotLook.Drop(look, "background", exists)
            assert.equals(SlotLook.PLAIN, look.background)
            assert.equals(border2, look.border)

            exists = existing("bg1")
            look = SlotLook.Choose(exists)
            SlotLook.Drop(look, "background", exists)
            assert.equals(SlotLook.PLAIN, look.border)
        end)

        it("describes art, a shared border and the plain version", function()
            local look = SlotLook.Choose(existing("bg1"))
            assert.equals("client art (bg1)", SlotLook.Describe(look, "background"))
            assert.equals("client art (part of bg1)", SlotLook.Describe(look, "border"))
            assert.equals("plain", SlotLook.Describe(look, "quality"))
        end)
    end)

    it("describes nothing chosen as plain", function()
        assert.equals("plain", SlotLook.Describe(nil, "background"))
        assert.equals("plain", SlotLook.Describe({}, "quality"))
    end)

    it("ships the client's slot border as the gates measured it", function()
        local border = SlotLook.CANDIDATES.border[1]
        assert.same({ kind = "file", name = "Interface\\Buttons\\UI-Quickslot2", outset = 13.5, y = -1, reach = 1 },
            border)
        assert.is_nil(SlotLook.CANDIDATES.background[1].bordered)
    end)

    it("ships the client's quality mark as the gates measured it", function()
        assert.same({ kind = "file", name = "Interface\\Common\\WhiteIconFrame" }, SlotLook.CANDIDATES.quality[1])
    end)

    it("lists only valid art records", function()
        local half = Layout.DEFAULTS.gap / 2
        for _, piece in ipairs(PIECES) do
            assert.equals("table", type(SlotLook.CANDIDATES[piece]))
            for _, record in ipairs(SlotLook.CANDIDATES[piece]) do
                assert.is_true(record.kind == "atlas" or record.kind == "file")
                assert.equals("string", type(record.name))
                assert.are_not.equal("", record.name)
                for _, field in ipairs({ "outset", "x", "y", "reach" }) do
                    assert.equals("number", type(record[field] or 0))
                end
                assert.is_true((record.reach or 0) >= 0 and (record.reach or 0) <= half)
                if record.bordered ~= nil then
                    assert.equals("boolean", type(record.bordered))
                    assert.equals("background", piece)
                end
            end
        end
    end)

    describe("QualityColor", function()
        local green, blue, gold = { r = 0, g = 1, b = 0 }, { r = 0, g = 0, b = 1 }, { r = 1, g = 0.8, b = 0 }

        local function colorOf(quality, sources)
            return { SlotLook.QualityColor(quality, sources) }
        end

        it("has no colour below common or for something that is no quality", function()
            local sources = { { [0] = green, [1] = green, [2] = green } }
            for _, quality in ipairs({ 0, -1 }) do
                assert.same({}, colorOf(quality, sources))
            end
            assert.same({}, colorOf(nil, sources))
            assert.same({}, colorOf("2", sources))
            assert.same({}, colorOf(9, sources))
        end)

        it("gives a colour from common up, also above epic", function()
            local sources = { { [1] = blue, [2] = green, [7] = gold } }
            assert.same({ 0, 0, 1 }, colorOf(1, sources))
            assert.same({ 0, 1, 0 }, colorOf(2, sources))
            assert.same({ 1, 0.8, 0 }, colorOf(7, sources))
        end)

        it("takes the first source that has the quality", function()
            local sources = { { [2] = green }, { [2] = blue, [3] = blue } }
            assert.same({ 0, 1, 0 }, colorOf(2, sources))
            assert.same({ 0, 0, 1 }, colorOf(3, sources))
        end)

        it("never errors on malformed input", function()
            for _, sources in ipairs({ {}, { {} }, { "x" }, { { [2] = "x" } }, { { [2] = { r = 1 } } } }) do
                assert.same({}, colorOf(2, sources))
            end
            assert.same({}, colorOf(2, nil))
            assert.same({}, colorOf(2, "x"))
            assert.same({ 0, 1, 0 }, colorOf(2, { { [2] = { r = 1 } }, { [2] = green } }))
        end)
    end)
end)
