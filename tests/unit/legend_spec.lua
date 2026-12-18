-- Spec for the pure part of UI/Legend.lua (T035): the category row list.
local load = require("tests.helpers.load").load

describe("ns.Legend.Rows", function()
    local ns

    before_each(function()
        ns = load("Logic/Categories.lua", {})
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

    it("Toggle does nothing without BaggerFrame", function()
        assert.has_no.errors(function()
            ns.Legend:Toggle()
        end)
    end)
end)
