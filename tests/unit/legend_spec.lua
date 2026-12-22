-- Spec for the pure part of UI/Legend.lua (T035): the category row list.
local load = require("tests.helpers.load").load

describe("ns.Legend.Rows", function()
    local ns

    before_each(function()
        ns = load("Logic/Categories.lua", {})
        load("Logic/BagKinds.lua", ns)
        load("UI/Legend.lua", ns)
    end)

    it("returns nothing for missing input", function()
        assert.same({}, ns.Legend.Rows(nil))
        assert.same({}, ns.Legend.Rows({}))
    end)

    it("lists every category in display order", function()
        local rows = ns.Legend.Rows(ns.Categories)
        local keys = {}
        for i, row in ipairs(rows) do
            keys[i] = row.key
        end
        assert.same({ "QUEST", "EQUIPMENT", "CONSUMABLE", "CRAFTING", "MISC", "JUNK" }, keys)
    end)

    it("carries label key and colour, with channels in 0..1", function()
        for _, row in ipairs(ns.Legend.Rows(ns.Categories)) do
            assert.equal("CAT_" .. row.key, row.labelKey)
            for _, ch in ipairs({ "r", "g", "b" }) do
                assert.is_true(row.color[ch] >= 0 and row.color[ch] <= 1)
            end
        end
    end)

    it("copies colours so callers cannot mutate the definitions", function()
        local rows = ns.Legend.Rows(ns.Categories)
        rows[1].color.r = 0
        assert.not_equal(0, ns.Categories.byKey.QUEST.color.r)
    end)

    -- 002 T008: text-only KEYRING row after the categories.
    -- enabled by T009: set to true when Legend.Rows takes the hasKeyring argument.
    local T009_DONE = true
    local case = T009_DONE and it or pending

    case("appends a text-only KEYRING row last when hasKeyring is true", function()
        local rows = ns.Legend.Rows(ns.Categories, true)
        local last = rows[#rows]
        assert.same({ key = "KEYRING", labelKey = "KEYRING_SECTION" }, last)
        assert.is_nil(last.color)
        assert.equal(#ns.Categories.list + 1, #rows)
    end)

    it("equals the 001 rows when hasKeyring is false or nil", function()
        local base = ns.Legend.Rows(ns.Categories)
        assert.same(base, ns.Legend.Rows(ns.Categories, false))
        assert.same(base, ns.Legend.Rows(ns.Categories, nil))
    end)

    -- 002 T011: no keyring -> exactly the six 001 rows, none text-only.
    it("has no keyring row when hasKeyring is false or nil", function()
        for _, arg in ipairs({ "nil", "false" }) do
            local rows = arg == "nil" and ns.Legend.Rows(ns.Categories, nil)
                or ns.Legend.Rows(ns.Categories, false)
            local keys = {}
            for i, row in ipairs(rows) do
                keys[i] = row.key
                assert.is_not_nil(row.color, arg)
                assert.not_equal("KEYRING_SECTION", row.labelKey, arg)
            end
            assert.same({ "QUEST", "EQUIPMENT", "CONSUMABLE", "CRAFTING", "MISC", "JUNK" }, keys, arg)
        end
    end)

    -- 006 T010: one text-only row per specialty-bag block, after the categories, before KEYRING.
    local function bagRow(kind)
        return { key = "SPECIALTY_BAG", labelKey = "BAG_KIND_" .. kind }
    end

    local function tail(rows)
        local out = {}
        for i = #ns.Categories.list + 1, #rows do
            out[#out + 1] = rows[i]
        end
        return out
    end

    it("adds one text-only row per bag kind, in order, before KEYRING", function()
        local rows = ns.Legend.Rows(ns.Categories, true, { "SOUL", "REAGENT" })
        assert.same({
            bagRow("SOUL"),
            bagRow("REAGENT"),
            { key = "KEYRING", labelKey = "KEYRING_SECTION" },
        }, tail(rows))
    end)

    it("ends with the bag-kind rows without a keyring", function()
        local rows = ns.Legend.Rows(ns.Categories, false, { "QUIVER" })
        assert.same({ bagRow("QUIVER") }, tail(rows))
    end)

    it("gives two equal rows for two equal kinds", function()
        local rows = ns.Legend.Rows(ns.Categories, false, { "SOUL", "SOUL" })
        assert.same({ bagRow("SOUL"), bagRow("SOUL") }, tail(rows))
    end)

    it("labels an unknown kind as a generic specialty bag", function()
        local rows = ns.Legend.Rows(ns.Categories, false, { "NO_SUCH_KIND" })
        assert.same({ bagRow("GENERIC") }, tail(rows))
    end)

    it("equals the 002 rows when bagKinds is nil or empty", function()
        for _, hasKeyring in ipairs({ true, false }) do
            local base = ns.Legend.Rows(ns.Categories, hasKeyring)
            assert.equal(#ns.Categories.list + (hasKeyring and 1 or 0), #base)
            assert.same(base, ns.Legend.Rows(ns.Categories, hasKeyring, nil))
            assert.same(base, ns.Legend.Rows(ns.Categories, hasKeyring, {}))
        end
    end)

    -- No CreateFrame exists here, so creating a frame would raise.
    it("SetBagKinds before the panel exists neither errors nor creates frames", function()
        assert.has_no.errors(function()
            ns.Legend:SetBagKinds({ "REAGENT" })
            ns.Legend:SetBagKinds({})
            ns.Legend:SetBagKinds(nil)
        end)
    end)

    it("SetBagKinds stores a copy of the caller's list", function()
        local kinds = { "SOUL", "REAGENT" }
        ns.Legend:SetBagKinds(kinds)
        kinds[1] = "QUIVER"
        kinds[3] = "AMMO"
        assert.same({ "SOUL", "REAGENT" }, ns.Legend.bagKinds)
    end)

    -- Width = 8 margin + 12 swatch + 6 gap + widest label + 8 margin, at least 190.
    it("Width keeps the minimum for short labels and for no labels", function()
        assert.equal(190, ns.Legend.Width({}, 8))
        assert.equal(190, ns.Legend.Width({ 40, 156 }, 8))
    end)

    it("Width grows to hold the widest label", function()
        assert.equal(191, ns.Legend.Width({ 157 }, 8))
        assert.equal(264, ns.Legend.Width({ 60, 230, 90 }, 8))
    end)

    it("Width rounds a fractional text width up", function()
        assert.equal(235, ns.Legend.Width({ 200.2 }, 8))
    end)

    it("Toggle does nothing without BaggerFrame", function()
        assert.has_no.errors(function()
            ns.Legend:Toggle()
        end)
    end)
end)
