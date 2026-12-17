-- Spec for Bagger/Logic/Categories.lua (T007; implementation lands in T011).
-- Source of truth: specs/001-combined-bag-categories/data-model.md § Category and research R8.
local load = require("tests.helpers.load").load

describe("ns.Categories", function()
    local ns, C

    before_each(function()
        ns = load("Logic/Categories.lua", {})
        C = ns.Categories
    end)

    local KEYS = { "QUEST", "JUNK", "EQUIPMENT", "CONSUMABLE", "CRAFTING", "MISC" }
    local PRECEDENCE = { QUEST = 1, JUNK = 2, EQUIPMENT = 3, CONSUMABLE = 4, CRAFTING = 5, MISC = 6 }
    local ORDER = { QUEST = 1, EQUIPMENT = 2, CONSUMABLE = 3, CRAFTING = 4, MISC = 5, JUNK = 6 }

    -- data-model.md class table; unlisted classes map to MISC.
    local CLASS_KEY = {
        [0] = "CONSUMABLE",
        [1] = "MISC",
        [2] = "EQUIPMENT",
        [3] = "MISC",
        [4] = "EQUIPMENT",
        [5] = "MISC",
        [6] = "EQUIPMENT",
        [7] = "CRAFTING",
        [8] = "MISC",
        [9] = "CRAFTING",
        [10] = "MISC",
        [11] = "MISC",
        [12] = "QUEST",
        [13] = "MISC",
        [14] = "MISC",
        [15] = "MISC",
    }

    -- research R8: item quality colours 0-7 as hex.
    local QUALITY_HEX = {
        [0] = "9D9D9D", -- poor
        [1] = "FFFFFF", -- common
        [2] = "1EFF00", -- uncommon
        [3] = "0070DD", -- rare
        [4] = "A335EE", -- epic
        [5] = "FF8000", -- legendary
        [6] = "E6CC80", -- artifact
        [7] = "00CCFF", -- heirloom
    }

    local function hex255(hex)
        return tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16)
    end

    local function sorted(t)
        local copy = {}
        for i, v in ipairs(t) do
            copy[i] = v
        end
        table.sort(copy)
        return copy
    end

    local function rgb(cat)
        local c = cat.color
        return c.r or c[1], c.g or c[2], c.b or c[3]
    end

    describe("keys", function()
        it("has exactly the six keys, each once", function()
            local seen, keys = {}, {}
            for _, cat in ipairs(C.list) do
                assert.is_nil(seen[cat.key], "duplicate key " .. tostring(cat.key))
                seen[cat.key] = true
                keys[#keys + 1] = cat.key
            end
            assert.are.same(sorted(KEYS), sorted(keys))
        end)

        it("indexes every category in byKey", function()
            for _, key in ipairs(KEYS) do
                assert.is_table(C.byKey[key])
                assert.are.equal(key, C.byKey[key].key)
            end
        end)

        it("gives every category a labelKey", function()
            for _, cat in ipairs(C.list) do
                assert.is_string(cat.labelKey)
                assert.is_truthy(#cat.labelKey > 0)
            end
        end)
    end)

    describe("precedence and order", function()
        it("uses the listed precedence values, a permutation of 1-6", function()
            local values = {}
            for _, key in ipairs(KEYS) do
                assert.are.equal(PRECEDENCE[key], C.byKey[key].precedence, key)
                values[#values + 1] = C.byKey[key].precedence
            end
            assert.are.same({ 1, 2, 3, 4, 5, 6 }, sorted(values))
        end)

        it("uses the listed order values, a permutation of 1-6", function()
            local values = {}
            for _, key in ipairs(KEYS) do
                assert.are.equal(ORDER[key], C.byKey[key].order, key)
                values[#values + 1] = C.byKey[key].order
            end
            assert.are.same({ 1, 2, 3, 4, 5, 6 }, sorted(values))
        end)

        it("sorts list by order", function()
            assert.are.equal(6, #C.list)
            for i, cat in ipairs(C.list) do
                assert.are.equal(i, cat.order)
            end
        end)
    end)

    describe("Lookup", function()
        it("maps every classID 0-15 per the data-model class table", function()
            for classID = 0, 15 do
                assert.are.equal(CLASS_KEY[classID], C.Lookup(classID, nil), "class " .. classID)
            end
        end)

        it("ignores the subclass when the class maps as a whole", function()
            assert.are.equal("EQUIPMENT", C.Lookup(2, 7))
            assert.are.equal("CONSUMABLE", C.Lookup(0, 3))
            assert.are.equal("QUEST", C.Lookup(12, 0))
        end)

        it("returns MISC for an unknown classID", function()
            assert.are.equal("MISC", C.Lookup(99, nil))
            assert.are.equal("MISC", C.Lookup(99, 1))
            assert.are.equal("MISC", C.Lookup(-1, nil))
        end)

        it("returns MISC for nil input", function()
            assert.are.equal("MISC", C.Lookup(nil, nil))
            assert.are.equal("MISC", C.Lookup(nil, 3))
        end)

        -- The contract does not say how the class table is exposed. This test assumes
        -- `ns.Categories.classMap` (the live table Lookup reads); T011 must expose it
        -- under that name, or this test and contracts/modules.md are adjusted together.
        it("honours a subclass override in a { default, [subclassID] } entry", function()
            C.classMap[2] = { default = "EQUIPMENT", [5] = "CRAFTING" }
            assert.are.equal("CRAFTING", C.Lookup(2, 5))
            assert.are.equal("EQUIPMENT", C.Lookup(2, 6))
            assert.are.equal("EQUIPMENT", C.Lookup(2, nil))
        end)

        it("accepts a plain [classID] = KEY entry", function()
            C.classMap[15] = "QUEST"
            assert.are.equal("QUEST", C.Lookup(15, nil))
            assert.are.equal("QUEST", C.Lookup(15, 2))
        end)
    end)

    describe("colours", function()
        it("keeps each channel in 0-1", function()
            for _, cat in ipairs(C.list) do
                local r, g, b = rgb(cat)
                for _, v in ipairs({ r, g, b }) do
                    assert.is_number(v)
                    assert.is_true(v >= 0 and v <= 1, cat.key)
                end
            end
        end)

        it("is at least 20 (0-255 scale) from every quality colour 0-7", function()
            for _, cat in ipairs(C.list) do
                local r, g, b = rgb(cat)
                r, g, b = r * 255, g * 255, b * 255
                for q = 0, 7 do
                    local qr, qg, qb = hex255(QUALITY_HEX[q])
                    local dist = math.sqrt((r - qr) ^ 2 + (g - qg) ^ 2 + (b - qb) ^ 2)
                    assert.is_true(dist >= 20, cat.key .. " too close to quality " .. q)
                end
            end
        end)
    end)
end)
