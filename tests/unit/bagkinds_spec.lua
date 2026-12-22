-- Spec for Logic/BagKinds.lua (006 T005).
-- Source of truth: specs/006-separate-specialty-bags/contracts/specialty-blocks.md § ns.BagKinds,
-- data-model.md § BagKind and research R1, R2 (final table, T012).
local load = require("tests.helpers.load").load

describe("ns.BagKinds", function()
    local ns, K

    before_each(function()
        ns = load("Logic/BagKinds.lua", {})
        K = ns.BagKinds
    end)

    -- Research R2, the final table after the client gates, in table order.
    local TABLE = {
        { kind = "QUIVER", bit = 1 },
        { kind = "AMMO", bit = 2 },
        { kind = "SOUL", bit = 4 },
        { kind = "ENCHANTING", bit = 64 },
    }

    -- Kinds of the initial table that got no row, with their bits.
    local DROPPED = {
        LEATHERWORKING = 8, INSCRIPTION = 16, HERB = 32, ENGINEERING = 128,
        GEM = 512, MINING = 1024, FISHING = 32768, COOKING = 65536,
    }

    local function readLocale(path)
        local file = assert(io.open(path, "r"))
        local text = "\n" .. file:read("*a")
        file:close()
        return text
    end

    local function allKinds()
        local kinds = { "REAGENT", "GENERIC" }
        for _, row in ipairs(K.LIST) do
            kinds[#kinds + 1] = row.kind
        end
        return kinds
    end

    describe("LIST", function()
        it("is the final table of research R2, in its order", function()
            assert.are.same(TABLE, K.LIST)
        end)

        it("has distinct positive bits and distinct kinds", function()
            local bits, kinds = {}, {}
            for _, row in ipairs(K.LIST) do
                assert.is_true(row.bit > 0)
                assert.is_nil(bits[row.bit])
                assert.is_nil(kinds[row.kind])
                bits[row.bit] = true
                kinds[row.kind] = true
            end
            assert.is_nil(kinds.REAGENT)
            assert.is_nil(kinds.GENERIC)
        end)
    end)

    describe("KindOf", function()
        it("gives REAGENT for the reagent bag, whatever the family", function()
            assert.are.equal("REAGENT", K.KindOf(0, true))
            assert.are.equal("REAGENT", K.KindOf(nil, true))
            assert.are.equal("REAGENT", K.KindOf(4, true))
            assert.are.equal("REAGENT", K.KindOf("x", true))
        end)

        it("gives the kind of each table bit", function()
            for _, row in ipairs(TABLE) do
                assert.are.equal(row.kind, K.KindOf(row.bit, false))
                assert.are.equal(row.kind, K.KindOf(row.bit, nil))
            end
        end)

        it("gives the first kind in table order for a mask with two known bits", function()
            assert.are.equal("QUIVER", K.KindOf(1 + 4, false))
            assert.are.equal("AMMO", K.KindOf(2 + 64, false))
            assert.are.equal("SOUL", K.KindOf(4 + 64, false))
        end)

        it("finds a known bit beside an unknown one", function()
            assert.are.equal("ENCHANTING", K.KindOf(64 + 256, false))
        end)

        it("gives GENERIC for the bits of the dropped kinds", function()
            for kind, bit in pairs(DROPPED) do
                assert.are.equal("GENERIC", K.KindOf(bit, false), kind)
            end
        end)

        it("gives GENERIC for unknown bits, 0, nil, negative and non-number families", function()
            assert.are.equal("GENERIC", K.KindOf(256, false))
            assert.are.equal("GENERIC", K.KindOf(2048, false))
            assert.are.equal("GENERIC", K.KindOf(131072, false))
            assert.are.equal("GENERIC", K.KindOf(0, false))
            assert.are.equal("GENERIC", K.KindOf(nil, false))
            assert.are.equal("GENERIC", K.KindOf(nil, nil))
            assert.are.equal("GENERIC", K.KindOf(-4, false))
            assert.are.equal("GENERIC", K.KindOf("4", false))
            assert.are.equal("GENERIC", K.KindOf({}, false))
            assert.are.equal("GENERIC", K.KindOf(true, false))
        end)
    end)

    describe("LabelKey", function()
        it("is BAG_KIND_<kind> for every kind", function()
            for _, kind in ipairs(allKinds()) do
                assert.are.equal("BAG_KIND_" .. kind, K.LabelKey(kind))
            end
        end)

        it("is BAG_KIND_GENERIC for nil and unknown values", function()
            assert.are.equal("BAG_KIND_GENERIC", K.LabelKey(nil))
            assert.are.equal("BAG_KIND_GENERIC", K.LabelKey("KEYRING"))
            assert.are.equal("BAG_KIND_GENERIC", K.LabelKey(4))
        end)

        it("is BAG_KIND_GENERIC for the dropped kinds", function()
            for kind in pairs(DROPPED) do
                assert.are.equal("BAG_KIND_GENERIC", K.LabelKey(kind), kind)
            end
        end)

        -- The locale files are read as text: running them would need a GetLocale stub, and ns.L
        -- falls back to the key, so a lookup would not catch a missing one.
        it("returns only keys that both locale files assign", function()
            for _, path in ipairs({ "Locale/enUS.lua", "Locale/ruRU.lua" }) do
                local text = readLocale(path)
                for _, kind in ipairs(allKinds()) do
                    local key = K.LabelKey(kind)
                    assert.is_truthy(text:find("[^%w_]" .. key .. "%s*="), path .. " lacks " .. key)
                end
            end
        end)

        it("leaves no BAG_KIND key of a dropped kind in the locale files", function()
            for _, path in ipairs({ "Locale/enUS.lua", "Locale/ruRU.lua" }) do
                local text = readLocale(path)
                for kind in pairs(DROPPED) do
                    assert.is_falsy(text:find("BAG_KIND_" .. kind, 1, true), path .. " still has " .. kind)
                end
            end
        end)

        it("names the reagent bag in ruRU as the client does", function()
            local text = readLocale("Locale/ruRU.lua")
            assert.is_truthy(text:find('BAG_KIND_REAGENT = "Сумка с реагентами"', 1, true))
        end)
    end)
end)
