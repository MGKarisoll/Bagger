-- Spec for the pure part of UI/Sections.lua (T032): header entries from layout.headers.
local load = require("tests.helpers.load").load

describe("ns.Sections.Entries", function()
    local ns

    before_each(function()
        ns = load("Logic/Categories.lua", {})
        load("UI/Sections.lua", ns)
    end)

    it("returns nothing for missing input", function()
        assert.same({}, ns.Sections.Entries(nil, ns.Categories))
        assert.same({}, ns.Sections.Entries({}, ns.Categories))
        assert.same({}, ns.Sections.Entries({}, nil))
    end)

    it("orders categories by Category.order, then EMPTY", function()
        local headers = {
            EMPTY = { x = 8, y = 300 },
            JUNK = { x = 8, y = 200 },
            QUEST = { x = 8, y = 8 },
            MISC = { x = 8, y = 100 },
        }
        local keys = {}
        for _, e in ipairs(ns.Sections.Entries(headers, ns.Categories)) do
            keys[#keys + 1] = e.key
        end
        assert.same({ "QUEST", "MISC", "JUNK", "EMPTY" }, keys)
    end)

    it("carries label key, colour and position for categories", function()
        local e = ns.Sections.Entries({ EQUIPMENT = { x = 8, y = 50 } }, ns.Categories)[1]
        assert.equals("CAT_EQUIPMENT", e.textKey)
        assert.same(ns.Categories.byKey.EQUIPMENT.color, e.color)
        assert.equals(8, e.x)
        assert.equals(50, e.y)
    end)

    it("leaves EMPTY uncoloured with the EMPTY text key", function()
        local e = ns.Sections.Entries({ EMPTY = { x = 8, y = 9 } }, ns.Categories)[1]
        assert.equals("EMPTY", e.textKey)
        assert.is_nil(e.color)
    end)

    it("skips sections without a header", function()
        local entries = ns.Sections.Entries({ QUEST = { x = 1, y = 2 } }, ns.Categories)
        assert.equals(1, #entries)
    end)
end)
